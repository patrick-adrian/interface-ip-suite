//==============================================================================
//  Class:        pcie_tlp_src_driver
//  Description:  Active TLP stream source. Sends queued TLPs beat by beat,
//                with idle cycles between and inside TLPs set by
//                pcie_tlp_cfg. TVALID never depends on TREADY; a presented
//                beat is held, unchanged, until its handshake.
//
//  put() enqueues without blocking; wait_done() blocks until the last beat
//  of a TLP has been accepted. Each sent TLP is also published on sent_mbx,
//  in order, so a scoreboard can pair it with the DUT's output.
//
//  Reset: while reset is sampled asserted, TVALID is low, and the TLP in
//  progress plus every queued TLP are dropped and marked aborted.
//
//  Timing convention: advance with `IP_WAIT_CLK(vif), sample vif.cb.*, drive
//  with nonblocking assignments.
//==============================================================================

class pcie_tlp_src_driver;

    virtual pcie_tlp_tb_if       vif;
    pcie_tlp_cfg                 cfg;
    mailbox #(pcie_tlp_txn)      sent_mbx;

    int unsigned                 num_issued;
    int unsigned                 num_sent;
    int unsigned                 num_aborted;

    protected pcie_tlp_txn       q[$];

    function new(virtual pcie_tlp_tb_if vif, pcie_tlp_cfg cfg);
        this.vif = vif;
        this.cfg = cfg;
        sent_mbx = new();
    endfunction

    // Source outputs to their idle values. Called at time 0 by the testbench.
    function void init_signals();
        vif.tvalid = 1'b0;
        vif.tdata  = '0;
        vif.tkeep  = '0;
        vif.tlast  = 1'b0;
    endfunction

    task run();
        fork
            drive();
        join_none
    endtask

    function void put(pcie_tlp_txn t);
        t.done    = 1'b0;
        t.aborted = 1'b0;
        q.push_back(t);
        num_issued++;
    endfunction

    function int unsigned outstanding();
        return num_issued - num_sent - num_aborted;
    endfunction

    task wait_done(pcie_tlp_txn t, int unsigned timeout = 100000);
        int unsigned n = 0;
        while (!t.done) begin
            `IP_WAIT_CLK(vif);
            if (++n > timeout)
                ip_report::fatal("PCIE_DRV", $sformatf("TLP not accepted after %0d cycles: %s",
                                                       n, t.convert2string()));
        end
    endtask

    protected function logic [255:0] garbage();
        logic [255:0] g;
        if (!cfg.idle_garbage) return '0;
        for (int i = 0; i < 8; i++) g[i*32 +: 32] = $urandom;
        return g;
    endfunction

    protected function void abort_all(ref pcie_tlp_txn cur);
        if (cur != null) begin
            cur.aborted = 1'b1;
            cur.done    = 1'b1;
            num_aborted++;
            cur = null;
        end
        while (q.size() > 0) begin
            pcie_tlp_txn t = q.pop_front();
            t.aborted = 1'b1;
            t.done    = 1'b1;
            num_aborted++;
        end
    endfunction

    protected task drive();
        pcie_tlp_txn  cur = null;
        logic [31:0]  dws[$];
        int unsigned  n   = cfg.lanes();
        int unsigned  beat, nbeats, gap, base, cnt;
        bit           presenting = 1'b0;
        logic [255:0] data;
        logic [7:0]   keep;

        forever begin
            `IP_WAIT_CLK(vif);
            n = cfg.lanes();
            if (!vif.cb.rst_n) begin
                vif.tvalid <= 1'b0;
                presenting = 1'b0;
                abort_all(cur);
                continue;
            end

            // Handshake of the beat presented in the cycle just ended.
            if (presenting && vif.cb.tready) begin
                presenting = 1'b0;
                if (++beat == nbeats) begin
                    cur.done = 1'b1;
                    num_sent++;
                    void'(sent_mbx.try_put(cur));
                    cur = null;
                end
            end
            if (presenting) continue;   // Hold the beat until accepted.

            if (cur == null && q.size() > 0) begin
                cur = q.pop_front();
                cur.pack(dws);
                nbeats = (dws.size() + n - 1) / n;
                beat   = 0;
                if (cur.gap_before >= 0)                                gap = cur.gap_before;
                else if ($urandom_range(0, 99) < cfg.tlp_gap_pct)       gap = $urandom_range(1, cfg.tlp_gap_max);
                else                                                    gap = 0;
            end

            if (cur == null || gap > 0 || $urandom_range(0, 99) >= cfg.valid_pct) begin
                if (gap > 0) gap--;
                vif.tvalid <= 1'b0;
                vif.tdata  <= garbage();
                vif.tkeep  <= 8'(garbage());
                vif.tlast  <= 1'(garbage());
                continue;
            end

            base = beat * n;
            cnt  = (dws.size() - base < n) ? dws.size() - base : n;
            data = garbage();
            keep = '0;
            for (int i = 0; i < cnt; i++) begin
                data[i*32 +: 32] = pcie_tlp_bswap(dws[base + i]);
                keep[i]          = 1'b1;
            end
            vif.tvalid <= 1'b1;
            vif.tdata  <= data;
            vif.tkeep  <= keep;
            vif.tlast  <= (beat == nbeats - 1);
            presenting = 1'b1;
        end
    endtask

endclass
