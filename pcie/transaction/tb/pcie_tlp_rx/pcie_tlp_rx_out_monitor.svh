//==============================================================================
//  Class:        pcie_tlp_rx_out_monitor
//  Description:  Passive monitor of the DUT output. Rebuilds each parsed TLP
//                from the output stream and publishes it on out_mbx at its
//                last-beat handshake. A TLP in progress when reset is sampled
//                is discarded.
//==============================================================================

class pcie_tlp_rx_out_monitor;

    virtual pcie_tlp_rx_out_if   vif;
    mailbox #(pcie_tlp_rx_out)   out_mbx;

    int unsigned                 num_published;
    int unsigned                 num_discarded;
    int unsigned                 stall_cycles;
    longint unsigned             cycle;
    longint unsigned             last_start_cycle;  // Of the most recent complete TLP
    longint unsigned             last_end_cycle;

    protected pcie_tlp_rx_out    cur;
    protected bit                cur_stalled;

    function new(virtual pcie_tlp_rx_out_if vif);
        this.vif = vif;
        out_mbx  = new();
    endfunction

    task run();
        forever begin
            `IP_WAIT_CLK(vif);
            cycle++;
            if (!vif.cb.rst_n) begin
                if (cur != null) num_discarded++;
                cur         = null;
                cur_stalled = 1'b0;
                continue;
            end
            if (vif.cb.tvalid && !vif.cb.tready) begin
                stall_cycles++;
                cur_stalled = 1'b1;
            end
            if (vif.cb.tvalid && vif.cb.tready) sample_beat();
        end
    endtask

    function bit idle();
        return cur == null;
    endfunction

    protected function void sample_beat();
        if (cur == null) begin
            cur             = new();
            cur.start_cycle = cycle;
            cur.hdr         = vif.cb.hdr;
            cur.kind        = tlp_kind_e'(vif.cb.kind);
        end else if (vif.cb.hdr !== cur.hdr || vif.cb.kind !== 5'(cur.kind)) begin
            cur.sideband_changed = 1'b1;
        end
        for (int i = 0; i < N; i++)
            if (vif.cb.tkeep[i]) cur.payload.push_back(pcie_tlp_bswap(vif.cb.tdata[i*32 +: 32]));
        cur.beats++;
        if (vif.cb.tlast) begin
            cur.err       = tlp_err_e'(vif.cb.err);
            cur.end_cycle    = cycle;
            cur.stalled      = cur_stalled;
            last_start_cycle = cur.start_cycle;
            last_end_cycle   = cycle;
            num_published++;
            void'(out_mbx.try_put(cur));
            ip_report::info("RX_OUT", cur.convert2string(), IP_DEBUG);
            cur         = null;
            cur_stalled = 1'b0;
        end
    endfunction

endclass
