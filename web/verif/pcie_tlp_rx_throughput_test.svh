//==============================================================================
//  Test:         pcie_tlp_rx_throughput_test
//  Intent:       Documented throughput and latency, measured:
//                  - Back to back with TREADY high, the input accepts one
//                    beat per cycle and stalls exactly one cycle after each
//                    TLP that needs a flush cycle (datasheet, "Timing":
//                    payload start lane S != 0 and the TLP ends in the beat
//                    where its last output beat begins).
//                  - Latency: the output's last beat is valid the cycle
//                    after the input's last beat (one cycle later when a
//                    flush is needed); payload beats are forwarded before
//                    the input TLP ends (cut-through).
//==============================================================================

class pcie_tlp_rx_throughput_test extends pcie_tlp_rx_base_test;

    function new(string name, pcie_tlp_rx_env env);
        super.new(name, env);
    endfunction

    // Flush-cycle condition from the datasheet, for a well-formed TLP.
    static function bit needs_flush(int unsigned h, int unsigned l, bit td);
        int unsigned s  = h % N;
        int unsigned b0 = h / N;
        int unsigned t  = h + l + (td ? 1 : 0);
        return (s != 0) && (l > 0) && ((t - 1) / N == b0 + (l - 1) / N);
    endfunction

    virtual task body();
        pcie_tlp_txn t;
        pcie_tlp_txn q[$];
        int unsigned beats = 0, flushes = 0, b2b0, stall0, cyc0;
        bit          f;

        env.cfg.valid_pct   = 100;
        env.cfg.tlp_gap_pct = 0;
        env.sink.ready_pct  = 100;

        // Every header size, digest, and short length, then reads
        for (int h = 0; h < 2; h++)
            for (int td = 0; td < 2; td++)
                for (int l = 1; l <= 2 * N + 1; l++) begin
                    t = tlp(pcie_pkg::TLP_MWR, h, l);
                    t.td = td;
                    q.push_back(t);
                end
        for (int i = 0; i < 8; i++) q.push_back(tlp(pcie_pkg::TLP_MRD, i % 2, 64));

        foreach (q[i]) begin
            beats += (q[i].expected_dws() + N - 1) / N;
            f = needs_flush(q[i].hdr_dws(), q[i].payload.size(), q[i].td);
            if (f && i != q.size() - 1) flushes++;
        end

        b2b0   = env.in_mon.back_to_back;
        stall0 = env.in_mon.stall_cycles;
        cyc0   = env.in_mon.num_beats;
        max_in_flight = q.size() + 1;
        foreach (q[i]) send(q[i]);
        env.wait_idle();

        ip_report::info("TEST", $sformatf("%0d TLPs, %0d beats, %0d flush stalls expected",
                                          q.size(), beats, flushes));
        void'(ip_report::check(env.in_mon.num_beats - cyc0 == beats, "TEST",
              $sformatf("%0d input beats, expected %0d", env.in_mon.num_beats - cyc0, beats)));
        void'(ip_report::check(env.in_mon.stall_cycles - stall0 == flushes, "TEST",
              $sformatf("%0d input stall cycles, expected %0d (one per flush)",
                        env.in_mon.stall_cycles - stall0, flushes)));
        void'(ip_report::check(env.in_mon.back_to_back - b2b0 == q.size() - 1 - flushes, "TEST",
              $sformatf("%0d back-to-back TLP starts, expected %0d",
                        env.in_mon.back_to_back - b2b0, q.size() - 1 - flushes)));

        // Latency, one TLP at a time
        for (int l = 1; l <= 2 * N + 1; l++) begin
            for (int h = 0; h < 2; h++) begin
                t = tlp(pcie_pkg::TLP_MWR, h, l);
                send(t);
                env.wait_idle();
                f = needs_flush(t.hdr_dws(), l, t.td);
                void'(ip_report::check(env.out_mon.last_end_cycle == env.in_mon.last_end_cycle + 1 + f,
                      "TEST", $sformatf("H%0d L%0d: output last beat %0d cycles after input last beat, expected %0d",
                                        t.hdr_dws(), l, env.out_mon.last_end_cycle - env.in_mon.last_end_cycle,
                                        1 + f)));
            end
        end
        t = tlp(pcie_pkg::TLP_MWR, 1, 8 * N);
        send(t);
        env.wait_idle();
        void'(ip_report::check(env.out_mon.last_start_cycle < env.in_mon.last_end_cycle, "TEST",
              "cut-through: the first payload beat must leave before the input TLP ends"));
    endtask

endclass
