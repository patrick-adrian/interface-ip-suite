//==============================================================================
//  Class:        axil_monitor
//  Description:  Passive AXI4-Lite monitor. Reconstructs complete
//                transactions from the five channels using only the bus.
//
//  Two output streams:
//    resp_mbx  A transaction is published in the cycle its response VALID is
//              first sampled. A response cannot be withdrawn once VALID is
//              high and its payload is stable, so this stream is in the
//              order the subordinate produced responses, which is what a
//              reference model needs. Within one cycle a read is published
//              before a write.
//    done_mbx  The same object, published again at the response handshake
//              with all timing fields filled in (for coverage and stats).
//==============================================================================

class axil_monitor;

    virtual axil_tb_if          vif;
    axil_cfg                    cfg;

    mailbox #(axil_txn)         resp_mbx;
    mailbox #(axil_txn)         done_mbx;

    int unsigned                num_published;
    longint unsigned            cycle;

    // Channel stall statistics (VALID high, READY low)
    int unsigned                stall_cycles[string];

    protected axil_txn          aw_pend[$];
    protected axil_txn          w_pend[$];
    protected axil_txn          ar_pend[$];
    protected axil_txn          b_cur;
    protected axil_txn          r_cur;

    function new(virtual axil_tb_if vif, axil_cfg cfg);
        this.vif = vif;
        this.cfg = cfg;
        resp_mbx = new();
        done_mbx = new();
        stall_cycles["AW"] = 0;
        stall_cycles["W"]  = 0;
        stall_cycles["B"]  = 0;
        stall_cycles["AR"] = 0;
        stall_cycles["R"]  = 0;
    endfunction

    task run();
        forever begin
            `IP_WAIT_CLK(vif);
            cycle++;
            if (!vif.cb.rst_n) begin
                aw_pend.delete();
                w_pend.delete();
                ar_pend.delete();
                b_cur = null;
                r_cur = null;
                continue;
            end
            sample_requests();
            sample_responses();
            sample_stalls();
        end
    endtask

    function bit idle();
        return aw_pend.size() == 0 && w_pend.size() == 0 && ar_pend.size() == 0
               && b_cur == null && r_cur == null;
    endfunction

    protected function void sample_requests();
        axil_txn t;
        if (vif.cb.awvalid && vif.cb.awready) begin
            t = new();
            t.kind       = AXIL_WRITE;
            t.addr       = vif.cb.awaddr & cfg.addr_mask();
            t.prot       = vif.cb.awprot;
            t.addr_cycle = cycle;
            aw_pend.push_back(t);
        end
        if (vif.cb.wvalid && vif.cb.wready) begin
            t = new();
            t.data       = vif.cb.wdata & cfg.data_mask();
            t.strb       = vif.cb.wstrb & cfg.strb_mask();
            t.data_cycle = cycle;
            w_pend.push_back(t);
        end
        if (vif.cb.arvalid && vif.cb.arready) begin
            t = new();
            t.kind       = AXIL_READ;
            t.addr       = vif.cb.araddr & cfg.addr_mask();
            t.prot       = vif.cb.arprot;
            t.addr_cycle = cycle;
            ar_pend.push_back(t);
        end
    endfunction

    protected function void sample_responses();
        axil_txn w;

        // New responses: reads first, then writes.
        if (vif.cb.rvalid && r_cur == null) begin
            if (ar_pend.size() == 0) begin
                ip_report::error("AXIL_MON", "RVALID with no accepted read address");
            end else begin
                r_cur                  = ar_pend.pop_front();
                r_cur.data             = vif.cb.rdata & cfg.data_mask();
                r_cur.resp             = vif.cb.rresp;
                r_cur.resp_valid_cycle = cycle;
                publish(r_cur);
            end
        end
        if (vif.cb.bvalid && b_cur == null) begin
            if (aw_pend.size() == 0 || w_pend.size() == 0) begin
                ip_report::error("AXIL_MON", "BVALID before both AW and W were accepted");
            end else begin
                b_cur                  = aw_pend.pop_front();
                w                      = w_pend.pop_front();
                b_cur.data             = w.data;
                b_cur.strb             = w.strb;
                b_cur.data_cycle       = w.data_cycle;
                b_cur.resp             = vif.cb.bresp;
                b_cur.resp_valid_cycle = cycle;
                publish(b_cur);
            end
        end

        // Handshakes complete the current responses.
        if (vif.cb.rvalid && vif.cb.rready && r_cur != null) begin
            r_cur.resp_cycle = cycle;
            r_cur.done       = 1'b1;
            void'(done_mbx.try_put(r_cur));
            r_cur = null;
        end
        if (vif.cb.bvalid && vif.cb.bready && b_cur != null) begin
            b_cur.resp_cycle = cycle;
            b_cur.done       = 1'b1;
            void'(done_mbx.try_put(b_cur));
            b_cur = null;
        end
    endfunction

    protected function void sample_stalls();
        if (vif.cb.awvalid && !vif.cb.awready) stall_cycles["AW"]++;
        if (vif.cb.wvalid  && !vif.cb.wready)  stall_cycles["W"]++;
        if (vif.cb.bvalid  && !vif.cb.bready)  stall_cycles["B"]++;
        if (vif.cb.arvalid && !vif.cb.arready) stall_cycles["AR"]++;
        if (vif.cb.rvalid  && !vif.cb.rready)  stall_cycles["R"]++;
    endfunction

    protected function void publish(axil_txn t);
        num_published++;
        void'(resp_mbx.try_put(t));
        ip_report::info("AXIL_MON", t.convert2string(), IP_DEBUG);
    endfunction

    function void report_stats();
        $display("AXI4-Lite monitor: %0d transactions; stall cycles AW=%0d W=%0d B=%0d AR=%0d R=%0d",
                 num_published, stall_cycles["AW"], stall_cycles["W"], stall_cycles["B"],
                 stall_cycles["AR"], stall_cycles["R"]);
    endfunction

endclass
