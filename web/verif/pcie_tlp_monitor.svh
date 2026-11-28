//==============================================================================
//  Class:        pcie_tlp_monitor
//  Description:  Passive TLP stream monitor. Rebuilds each TLP from the
//                stream alone and publishes it on pkt_mbx at its last-beat
//                handshake. A TLP in progress when reset is sampled is
//                discarded (counted in num_discarded).
//==============================================================================

class pcie_tlp_monitor;

    virtual pcie_tlp_tb_if       vif;
    pcie_tlp_cfg                 cfg;
    mailbox #(pcie_tlp_pkt)      pkt_mbx;

    int unsigned                 num_published;
    int unsigned                 num_discarded;
    int unsigned                 num_beats;
    int unsigned                 stall_cycles;      // TVALID high, TREADY low
    int unsigned                 back_to_back;      // TLP whose first beat follows the previous TLP's last
    longint unsigned             cycle;
    longint unsigned             last_start_cycle;  // Of the most recent complete TLP
    longint unsigned             last_end_cycle;

    protected pcie_tlp_pkt       cur;

    function new(virtual pcie_tlp_tb_if vif, pcie_tlp_cfg cfg);
        this.vif = vif;
        this.cfg = cfg;
        pkt_mbx  = new();
    endfunction

    task run();
        forever begin
            `IP_WAIT_CLK(vif);
            cycle++;
            if (!vif.cb.rst_n) begin
                if (cur != null) num_discarded++;
                cur = null;
                continue;
            end
            if (vif.cb.tvalid && !vif.cb.tready) stall_cycles++;
            if (vif.cb.tvalid && vif.cb.tready) sample_beat();
        end
    endtask

    function bit idle();
        return cur == null;
    endfunction

    protected function void sample_beat();
        if (cur == null) begin
            cur = new();
            cur.start_cycle = cycle;
            if (num_published > 0 && cycle == last_end_cycle + 1) back_to_back++;
        end
        for (int i = 0; i < cfg.lanes(); i++)
            if (vif.cb.tkeep[i]) cur.dws.push_back(pcie_tlp_bswap(vif.cb.tdata[i*32 +: 32]));
        cur.beats++;
        num_beats++;
        if (vif.cb.tlast) begin
            cur.end_cycle    = cycle;
            last_start_cycle = cur.start_cycle;
            last_end_cycle   = cycle;
            num_published++;
            void'(pkt_mbx.try_put(cur));
            ip_report::info("PCIE_MON", cur.convert2string(), IP_DEBUG);
            cur = null;
        end
    endfunction

    function void report_stats();
        $display("TLP stream monitor: %0d TLPs, %0d beats, %0d stall cycles, %0d back-to-back, %0d discarded by reset",
                 num_published, num_beats, stall_cycles, back_to_back, num_discarded);
    endfunction

endclass
