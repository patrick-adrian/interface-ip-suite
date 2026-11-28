//==============================================================================
//  Test:         pcie_tlp_rx_malformed_test
//  Intent:       Each mandatory Malformed TLP check, and the priority
//                between them:
//                  - TLP size differs from header + Length + digest: payload
//                    short or long by 1 to 3 DW, long by one or two beats,
//                    digest missing, extra DWs after a TLP without payload,
//                    a TLP longer than the input beat counter
//                  - TLP ends inside its header (each possible point)
//                  - TLP Prefix present; reserved Fmt values
//                  - priority: Fmt/Type over truncation, truncation over
//                    Max_Payload_Size, Max_Payload_Size over size, size over
//                    the optional checks
//                Payload, digest, and Poisoned TLPs that are well formed do
//                not raise errors (covered by the other tests).
//==============================================================================

class pcie_tlp_rx_malformed_test extends pcie_tlp_rx_base_test;

    function new(string name, pcie_tlp_rx_env env);
        super.new(name, env);
    endfunction

    virtual task body();
        pcie_tlp_txn t;
        int unsigned lens[4]  = '{1, 2, N, N + 1};
        int unsigned extra[3] = '{N, N + 1, 2 * N + 1};

        // Payload size mismatch
        for (int h = 0; h < 2; h++)
            for (int td = 0; td < 2; td++)
                foreach (lens[i])
                    for (int d = -3; d <= 3; d++) begin
                        if (d == 0 || -d > int'(lens[i]) + td) continue;
                        t = tlp(pcie_pkg::TLP_MWR, h, lens[i]);
                        t.td          = td;
                        t.size_adjust = d;
                        send_expect(t, pcie_pkg::TLP_MWR, pcie_pkg::TLP_ERR_LENGTH,
                                    $sformatf("H%0d TD%0d L%0d size%s%0d", h ? 4 : 3, td, lens[i],
                                              d > 0 ? "+" : "", d));
                    end

        // Extra DWs reaching one or two beats past the payload: the last
        // payload beat must wait for the input TLP to end
        for (int h = 0; h < 2; h++)
            for (int td = 0; td < 2; td++)
                foreach (lens[i])
                    foreach (extra[j]) begin
                        t = tlp(pcie_pkg::TLP_MWR, h, lens[i]);
                        t.td          = td;
                        t.size_adjust = extra[j];
                        send_expect(t, pcie_pkg::TLP_MWR, pcie_pkg::TLP_ERR_LENGTH,
                                    $sformatf("H%0d TD%0d L%0d size+%0d", h ? 4 : 3, td, lens[i], extra[j]));
                    end

        // Longer than the input beat counter (4095 beats): it must saturate
        t = tlp(pcie_pkg::TLP_MWR, 1, 2);
        t.size_adjust = 4100 * N;
        send_expect(t, pcie_pkg::TLP_MWR, pcie_pkg::TLP_ERR_LENGTH, "4100 beats of extra DWs");

        // TLPs without payload: extra DWs, missing digest
        for (int h = 0; h < 2; h++)
            for (int d = 1; d <= 3; d++) begin
                t = tlp(pcie_pkg::TLP_MRD, h, 8);
                t.size_adjust = d;
                send_expect(t, pcie_pkg::TLP_MRD, pcie_pkg::TLP_ERR_LENGTH, $sformatf("MRd +%0d DW", d));
            end
        t = tlp(pcie_pkg::TLP_CPL);
        t.size_adjust = 1;
        send_expect(t, pcie_pkg::TLP_CPL, pcie_pkg::TLP_ERR_LENGTH, "Cpl +1 DW");
        t = tlp(pcie_pkg::TLP_MRD, 1, 4);
        t.td = 1;
        t.size_adjust = -1;
        send_expect(t, pcie_pkg::TLP_MRD, pcie_pkg::TLP_ERR_LENGTH, "MRd digest missing");
        t = tlp(pcie_pkg::TLP_MSG, 1);
        t.td = 0;
        t.size_adjust = 1;
        send_expect(t, pcie_pkg::TLP_MSG, pcie_pkg::TLP_ERR_LENGTH, "Msg extra DW (looks like a digest)");

        // Truncated inside the header
        for (int n = 1; n <= 2; n++) begin
            t = tlp(pcie_pkg::TLP_MWR, 0, 4);
            t.truncate_to = n;
            send_expect(t, pcie_pkg::TLP_MWR, pcie_pkg::TLP_ERR_TRUNCATED, $sformatf("3DW cut at %0d", n));
            t = tlp(pcie_pkg::TLP_CPL);
            t.truncate_to = n;
            send_expect(t, pcie_pkg::TLP_CPL, pcie_pkg::TLP_ERR_TRUNCATED, $sformatf("Cpl cut at %0d", n));
        end
        for (int n = 1; n <= 3; n++) begin
            t = tlp(pcie_pkg::TLP_MRD, 1, 4);
            t.truncate_to = n;
            send_expect(t, pcie_pkg::TLP_MRD, pcie_pkg::TLP_ERR_TRUNCATED, $sformatf("4DW cut at %0d", n));
            t = tlp(pcie_pkg::TLP_MSGD, 1, 2);
            t.truncate_to = n;
            send_expect(t, pcie_pkg::TLP_MSGD, pcie_pkg::TLP_ERR_TRUNCATED, $sformatf("MsgD cut at %0d", n));
        end

        // TLP Prefix (any size), reserved Fmt
        for (int n = 0; n < 6; n++) begin
            t = tlp(pcie_pkg::TLP_MWR, 1, n + 1);
            t.set_fmt_type(3'b100, 5'($urandom));
            if (n == 0) t.truncate_to = 1;
            send_expect(t, pcie_pkg::TLP_PREFIX, pcie_pkg::TLP_ERR_PREFIX, "prefix");
        end
        for (int f = 5; f < 8; f++) begin
            t = tlp(pcie_pkg::TLP_MWR, 1, 2);
            t.set_fmt_type(3'(f), 5'b00000);
            send_expect(t, pcie_pkg::TLP_UNDEF, pcie_pkg::TLP_ERR_FMT_TYPE, $sformatf("Fmt %03b", f));
        end

        // Priority
        t = tlp(pcie_pkg::TLP_MRD, 0, 4);
        t.set_fmt_type(3'b000, 5'b00011);
        t.truncate_to = 1;
        send_expect(t, pcie_pkg::TLP_UNDEF, pcie_pkg::TLP_ERR_FMT_TYPE, "undefined type and truncated");

        t = tlp(pcie_pkg::TLP_MWR, 1, 40);
        t.size_adjust = 2;
        send_expect(t, pcie_pkg::TLP_MWR, pcie_pkg::TLP_ERR_LENGTH, "size error, MPS 4096");

        env.wait_idle();
        env.set_mps(3'd0);      // 128 bytes = 32 DW
        t = tlp(pcie_pkg::TLP_MWR, 1, 40);
        t.truncate_to = 2;
        send_expect(t, pcie_pkg::TLP_MWR, pcie_pkg::TLP_ERR_TRUNCATED, "truncated and over MPS");
        t = tlp(pcie_pkg::TLP_MWR, 1, 40);
        t.size_adjust = 2;
        send_expect(t, pcie_pkg::TLP_MWR, pcie_pkg::TLP_ERR_MPS, "over MPS and wrong size");
        env.wait_idle();
        env.set_mps(3'd5);

        // Size error with byte-enable and 4-KB violations
        t = tlp(pcie_pkg::TLP_MWR, 0, 3);
        t.hdr_dw[1][7:4] = 4'b0000;
        t.size_adjust    = -1;
        send_expect(t, pcie_pkg::TLP_MWR, pcie_pkg::TLP_ERR_LENGTH, "size error and Last BE 0");
        t = tlp(pcie_pkg::TLP_IOWR);
        t.tc          = 3'd1;
        t.size_adjust = 1;
        send_expect(t, pcie_pkg::TLP_IOWR, pcie_pkg::TLP_ERR_LENGTH, "size error and TC on IOWr");
    endtask

endclass
