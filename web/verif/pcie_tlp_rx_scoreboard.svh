//==============================================================================
//  Class:        pcie_tlp_rx_scoreboard
//  Description:  Pairs each parsed TLP on the DUT output with the TLP the
//                DUT received (in order; the parser neither drops nor
//                reorders TLPs) and checks it against pcie_tlp_rx_model:
//                kind, error code, header sideband, payload, beat count,
//                and sideband held constant across beats. When the test
//                attached an expected result to the stimulus, that is
//                checked too.
//
//  The output's last beat is emitted only after the input TLP has ended, so
//  the received TLP is always published before its parsed output.
//==============================================================================

class pcie_tlp_rx_scoreboard;

    mailbox #(pcie_tlp_pkt)      in_mbx;     // Input monitor
    mailbox #(pcie_tlp_rx_out)   out_mbx;    // Output monitor
    mailbox #(pcie_tlp_txn)      sent_mbx;   // Driver: stimulus objects, in send order
    pcie_tlp_rx_model            model;
    pcie_tlp_rx_cov              cov;
    pcie_tlp_cov                 pcov;

    logic [2:0]                  mps_enc = 3'd0;    // Kept equal to the DUT input by the env

    int unsigned                 num_checked;
    int unsigned                 num_flushed;       // Received TLPs whose output was lost to reset
    int unsigned                 num_directed;
    int unsigned                 num_err[tlp_err_e];

    protected longint unsigned   last_in_end = 0;
    protected bit                have_last_in = 0;

    function new(mailbox #(pcie_tlp_pkt) in_mbx, mailbox #(pcie_tlp_rx_out) out_mbx,
                 mailbox #(pcie_tlp_txn) sent_mbx, pcie_tlp_rx_model model,
                 pcie_tlp_rx_cov cov, pcie_tlp_cov pcov);
        this.in_mbx   = in_mbx;
        this.out_mbx  = out_mbx;
        this.sent_mbx = sent_mbx;
        this.model    = model;
        this.cov      = cov;
        this.pcov     = pcov;
    endfunction

    task run();
        fork
            process();
        join_none
    endtask

    protected task process();
        pcie_tlp_rx_out o;
        forever begin
            out_mbx.get(o);
            check(o);
        end
    endtask

    // Drops received TLPs that have no output (called after a reset).
    function void flush();
        pcie_tlp_pkt p;
        pcie_tlp_txn t;
        while (in_mbx.try_get(p)) num_flushed++;
        while (sent_mbx.try_get(t)) ;
        have_last_in = 0;
    endfunction

    protected function void check(pcie_tlp_rx_out o);
        pcie_tlp_pkt    p;
        pcie_tlp_txn    t;
        pcie_tlp_rx_exp e;
        logic [31:0]    sent_dws[$];
        string          what;
        int unsigned    exp_beats;
        bit             b2b;

        if (!in_mbx.try_get(p)) begin
            ip_report::error("SB", {"output TLP with no received TLP: ", o.convert2string()});
            return;
        end
        num_checked++;

        // The stream monitor must see exactly what the driver sent.
        if (sent_mbx.try_get(t)) begin
            t.pack(sent_dws);
            void'(ip_report::check(sent_dws == p.dws, "SB",
                  $sformatf("received TLP differs from stimulus %s: %s", t.convert2string(),
                            p.convert2string())));
        end else begin
            t = null;
            ip_report::error("SB", "received TLP with no stimulus record");
        end

        e    = model.predict(p, mps_enc);
        what = $sformatf("%s | %s", (t != null) ? t.convert2string() : p.convert2string(),
                         o.convert2string());

        void'(ip_report::check(o.kind == e.kind, "SB",
              $sformatf("%s: kind expected %s", what, pcie_tlp_kind_name(e.kind))));
        void'(ip_report::check(o.err == e.err, "SB",
              $sformatf("%s: error expected %s", what, pcie_tlp_err_name(e.err))));
        for (int i = 0; i < 4; i++)
            void'(ip_report::check(o.hdr_dw(i) === e.hdr[i], "SB",
                  $sformatf("%s: hdr DW%0d = %h, expected %h", what, i, o.hdr_dw(i), e.hdr[i])));
        void'(ip_report::check(o.payload.size() == e.payload.size(), "SB",
              $sformatf("%s: %0d payload DW, expected %0d", what, o.payload.size(), e.payload.size())));
        for (int i = 0; i < o.payload.size() && i < e.payload.size(); i++) begin
            if (!ip_report::check(o.payload[i] === e.payload[i], "SB",
                    $sformatf("%s: payload DW%0d = %h, expected %h", what, i, o.payload[i], e.payload[i])))
                break;
        end
        exp_beats = (e.payload.size() == 0) ? 1 : (e.payload.size() + N - 1) / N;
        void'(ip_report::check(o.beats == exp_beats, "SB",
              $sformatf("%s: %0d beats, expected %0d", what, o.beats, exp_beats)));
        void'(ip_report::check(!o.sideband_changed, "SB",
              $sformatf("%s: header sideband changed within the TLP", what)));

        if (t != null && t.has_expect) begin
            num_directed++;
            void'(ip_report::check(o.kind == t.exp_kind && o.err == t.exp_err, "TEST",
                  $sformatf("%s: directed expectation kind=%s err=%s", what,
                            pcie_tlp_kind_name(t.exp_kind), pcie_tlp_err_name(t.exp_err))));
        end

        b2b = have_last_in && (p.start_cycle == last_in_end + 1);
        last_in_end  = p.end_cycle;
        have_last_in = 1;

        if (num_err.exists(o.err)) num_err[o.err]++;
        else                       num_err[o.err] = 1;
        cov.sample(p, o, e, mps_enc, b2b);
        pcov.sample(p);
        ip_report::info("SB", {"checked ", what}, IP_DEBUG);
    endfunction

    function void report();
        string s = "";
        foreach (num_err[k]) s = {s, $sformatf(" %s=%0d", pcie_tlp_err_name(k), num_err[k])};
        $display("Scoreboard: %0d TLPs checked (%0d with directed expectations), %0d flushed by reset; by error:%s",
                 num_checked, num_directed, num_flushed, s);
    endfunction

endclass
