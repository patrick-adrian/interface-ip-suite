//==============================================================================
//  Class:        axil_master_driver
//  Description:  Active AXI4-Lite manager.
//
//  Processes:
//    wr_req  drives AW and W together, cycle by cycle, so their relative
//            timing is set only by each transaction's addr_delay/data_delay
//            (AW-first, W-first, and same-cycle are all reachable).
//    rd_req  drives AR.
//    b_rsp / r_rsp  drive BREADY / RREADY (randomized backpressure) and
//            complete transactions at the response handshake.
//  Requests can be outstanding while responses are backpressured, and reads
//  proceed in parallel with writes.
//
//  put() enqueues without blocking; write()/read() block until the response.
//  Responses are matched in request order, which is how AXI4-Lite (no ID
//  signals) orders them.
//
//  Timing convention: advance with `IP_WAIT_CLK(vif), sample vif.cb.*, drive
//  with nonblocking assignments. VALID is never made to depend on READY.
//==============================================================================

class axil_master_driver;

    virtual axil_tb_if   vif;
    axil_cfg             cfg;

    protected axil_txn   aw_q[$];
    protected axil_txn   w_q[$];
    protected axil_txn   b_q[$];
    protected axil_txn   ar_q[$];
    protected axil_txn   r_q[$];

    int unsigned         num_issued;
    int unsigned         num_completed;

    function new(virtual axil_tb_if vif, axil_cfg cfg);
        this.vif = vif;
        this.cfg = cfg;
    endfunction

    // Manager outputs to their idle values. Called at time 0 by the testbench.
    function void init_signals();
        vif.awvalid = 1'b0;
        vif.awaddr  = '0;
        vif.awprot  = '0;
        vif.wvalid  = 1'b0;
        vif.wdata   = '0;
        vif.wstrb   = '0;
        vif.bready  = 1'b0;
        vif.arvalid = 1'b0;
        vif.araddr  = '0;
        vif.arprot  = '0;
        vif.rready  = 1'b0;
    endfunction

    task run();
        fork
            wr_req();
            rd_req();
            b_rsp();
            r_rsp();
        join_none
    endtask

    function void put(axil_txn t);
        t.done = 1'b0;
        if (t.kind == AXIL_WRITE) begin
            aw_q.push_back(t);
            w_q.push_back(t);
            b_q.push_back(t);
        end else begin
            ar_q.push_back(t);
            r_q.push_back(t);
        end
        num_issued++;
    endfunction

    function int unsigned outstanding();
        return num_issued - num_completed;
    endfunction

    task wait_done(axil_txn t);
        int unsigned n = 0;
        while (!t.done) begin
            `IP_WAIT_CLK(vif);
            if (++n > cfg.resp_timeout)
                ip_report::fatal("AXIL_DRV", $sformatf("no response after %0d cycles: %s",
                                                       n, t.convert2string()));
        end
    endtask

    task write(logic [63:0] addr, logic [63:0] data, logic [7:0] strb, output logic [1:0] resp);
        axil_txn t = axil_txn::make(cfg, AXIL_WRITE, addr, data, strb);
        put(t);
        wait_done(t);
        resp = t.resp;
    endtask

    task read(logic [63:0] addr, output logic [63:0] data, output logic [1:0] resp);
        axil_txn t = axil_txn::make(cfg, AXIL_READ, addr);
        put(t);
        wait_done(t);
        data = t.data;
        resp = t.resp;
    endtask

    //--------------------------------------------------------------------------
    // Request processes
    //--------------------------------------------------------------------------
    protected function logic [63:0] garbage64();
        return cfg.idle_garbage ? {$urandom, $urandom} : '0;
    endfunction

    // One request channel's state: the transaction being presented and the
    // cycles left before VALID is asserted.
    typedef struct {
        axil_txn     t;
        int unsigned wait_cycles;
    } chan_t;

    // Advances one channel by a cycle. Returns 1 when VALID should be driven
    // high in the coming cycle.
    protected function bit step_chan(ref chan_t c, ref axil_txn q[$], input bit handshake,
                                     input bit use_data_delay);
        if (handshake) c.t = null;
        if (c.t == null && q.size() > 0) begin
            c.t           = q.pop_front();
            c.wait_cycles = use_data_delay ? c.t.data_delay : c.t.addr_delay;
        end
        if (c.t == null) return 1'b0;
        if (c.wait_cycles > 0) begin
            c.wait_cycles--;
            return 1'b0;
        end
        return 1'b1;
    endfunction

    // VALID is low during reset and at the first edge after reset release
    // (AXI reset rule): requests are only presented after an edge at which
    // reset is sampled released.
    protected task wr_req();
        chan_t aw = '{t: null, wait_cycles: 0};
        chan_t w  = '{t: null, wait_cycles: 0};
        bit    aw_go, w_go;
        forever begin
            `IP_WAIT_CLK(vif);
            if (!vif.cb.rst_n) begin
                vif.awvalid <= 1'b0;
                vif.wvalid  <= 1'b0;
                continue;
            end
            aw_go = step_chan(aw, aw_q, vif.cb.awvalid && vif.cb.awready, 1'b0);
            w_go  = step_chan(w,  w_q,  vif.cb.wvalid  && vif.cb.wready,  1'b1);

            vif.awvalid <= aw_go;
            vif.awaddr  <= aw_go ? (aw.t.addr & cfg.addr_mask()) : garbage64();
            vif.awprot  <= aw_go ? aw.t.prot : 3'(garbage64());

            vif.wvalid  <= w_go;
            vif.wdata   <= w_go ? (w.t.data & cfg.data_mask()) : garbage64();
            vif.wstrb   <= w_go ? (w.t.strb & cfg.strb_mask()) : 8'(garbage64());
        end
    endtask

    protected task rd_req();
        chan_t ar = '{t: null, wait_cycles: 0};
        bit    ar_go;
        forever begin
            `IP_WAIT_CLK(vif);
            if (!vif.cb.rst_n) begin
                vif.arvalid <= 1'b0;
                continue;
            end
            ar_go = step_chan(ar, ar_q, vif.cb.arvalid && vif.cb.arready, 1'b0);
            vif.arvalid <= ar_go;
            vif.araddr  <= ar_go ? (ar.t.addr & cfg.addr_mask()) : garbage64();
            vif.arprot  <= ar_go ? ar.t.prot : 3'(garbage64());
        end
    endtask

    //--------------------------------------------------------------------------
    // Response processes
    //--------------------------------------------------------------------------
    protected task b_rsp();
        axil_txn t;
        forever begin
            vif.bready <= ($urandom_range(0, 99) < cfg.bready_pct);
            `IP_WAIT_CLK(vif);
            if (vif.cb.rst_n && vif.cb.bvalid && vif.cb.bready) begin
                if (b_q.size() == 0) begin
                    ip_report::error("AXIL_DRV", "B response with no outstanding write");
                    continue;
                end
                t      = b_q.pop_front();
                t.resp = vif.cb.bresp;
                complete(t);
            end
        end
    endtask

    protected task r_rsp();
        axil_txn t;
        forever begin
            vif.rready <= ($urandom_range(0, 99) < cfg.rready_pct);
            `IP_WAIT_CLK(vif);
            if (vif.cb.rst_n && vif.cb.rvalid && vif.cb.rready) begin
                if (r_q.size() == 0) begin
                    ip_report::error("AXIL_DRV", "R response with no outstanding read");
                    continue;
                end
                t      = r_q.pop_front();
                t.data = vif.cb.rdata & cfg.data_mask();
                t.resp = vif.cb.rresp;
                complete(t);
            end
        end
    endtask

    protected function void complete(axil_txn t);
        t.done = 1'b1;
        num_completed++;
        ip_report::info("AXIL_DRV", {"done ", t.convert2string()}, IP_DEBUG);
    endfunction

endclass
