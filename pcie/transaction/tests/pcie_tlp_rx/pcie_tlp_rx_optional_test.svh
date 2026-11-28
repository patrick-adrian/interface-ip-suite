//==============================================================================
//  Test:         pcie_tlp_rx_optional_test
//  Intent:       The receiver checks the specification makes optional, each
//                expected as an error when CHECK_OPTIONAL = 1 and as no
//                error when it is 0:
//                  - I/O and Configuration Request fields: TC, Attr, AT,
//                    Length, Last DW BE, for all six request types
//                  - Byte enables: every First/Last DW BE pair for Memory
//                    Requests of 1 DW, 2 DW QW-aligned, 2 DW not aligned,
//                    and 3 DW
//                  - 4-KB boundary: accesses ending exactly at a page end
//                    (legal) and one DW past it, for several lengths
//                  - priority among the three
//                Reserved bits must not be checked: TLPs with reserved DW0
//                bits set, and I/O and Configuration Requests with Attr[2]
//                or TH set, parse without error.
//==============================================================================

class pcie_tlp_rx_optional_test extends pcie_tlp_rx_base_test;

    function new(string name, pcie_tlp_rx_env env);
        super.new(name, env);
    endfunction

    // Byte-enable rules, stated as the legal value sets.
    static function bit be_legal(int unsigned len, bit qw_aligned, logic [3:0] f, logic [3:0] l);
        if (len == 1) return l == 4'b0000;
        if (f == 4'b0000 || l == 4'b0000) return 0;
        if (len == 2 && qw_aligned) return 1;
        return (f inside {4'b1111, 4'b1110, 4'b1100, 4'b1000}) &&
               (l inside {4'b1111, 4'b0111, 4'b0011, 4'b0001});
    endfunction

    protected function pcie_tlp_txn mem_at(tlp_kind_e k, bit hdr4, int unsigned len, int unsigned dw_off);
        pcie_tlp_txn t = tlp(k, hdr4, len);
        logic [63:0] a = t.addr();
        a[11:0] = 12'(dw_off * 4);
        t.set_addr(a);
        t.th = 0;
        t.pick_bes(len, 1'b1);
        return t;
    endfunction

    virtual task body();
        pcie_tlp_txn t;
        tlp_kind_e   iocfg[6] = '{pcie_pkg::TLP_IORD, pcie_pkg::TLP_IOWR, pcie_pkg::TLP_CFGRD0,
                                  pcie_pkg::TLP_CFGWR0, pcie_pkg::TLP_CFGRD1, pcie_pkg::TLP_CFGWR1};
        int unsigned klens[5] = '{2, 3, 16, 255, 1024};

        // I/O and Configuration Request field rules
        foreach (iocfg[i]) begin
            for (int field = 0; field < 5; field++) begin
                t = tlp(iocfg[i]);
                case (field)
                    0: t.tc   = 3'($urandom_range(1, 7));
                    1: t.attr = 2'($urandom_range(1, 3));
                    2: t.at   = 2'($urandom_range(1, 3));
                    3: begin
                        t.set_len(2);
                        if (t.has_data()) t.fill_payload(2);
                    end
                    default: t.hdr_dw[1][7:4] = 4'($urandom_range(1, 15));
                endcase
                send_expect(t, iocfg[i], opt(pcie_pkg::TLP_ERR_IO_CFG), $sformatf("field %0d", field));
            end
            // Reserved for these requests, so not checked
            t = tlp(iocfg[i]);
            t.attr2 = 1;
            t.th    = 1;
            send_expect(t, iocfg[i], pcie_pkg::TLP_ERR_NONE, "Attr[2] and TH set");
        end

        // Reserved DW0 bits on every defined kind
        for (int k = 0; k < PCIE_TLP_NUM_KINDS - 2; k++) begin
            t = tlp(tlp_kind_e'(k), 1, (tlp_kind_e'(k) == pcie_pkg::TLP_CAS) ? 2 : 1);
            t.rsvd_23 = 1;
            t.rsvd_19 = 1;
            send_expect(t, tlp_kind_e'(k), pcie_pkg::TLP_ERR_NONE, "reserved DW0 bits set");
        end

        // Byte enables: all 256 pairs for four request shapes
        for (int shape = 0; shape < 4; shape++) begin
            int unsigned len  = (shape == 0) ? 1 : (shape == 3) ? 3 : 2;
            bit          qw   = (shape == 1);
            for (int f = 0; f < 16; f++) begin
                for (int l = 0; l < 16; l++) begin
                    t = mem_at((f + l) % 2 ? pcie_pkg::TLP_MRD : pcie_pkg::TLP_MWR, l % 3 == 0, len,
                               qw ? 2 * $urandom_range(0, 400) : 2 * $urandom_range(0, 400) + 1);
                    t.hdr_dw[1][7:0] = {4'(l), 4'(f)};
                    send_expect(t, t.kind(),
                                be_legal(len, qw, 4'(f), 4'(l)) ? pcie_pkg::TLP_ERR_NONE
                                                               : opt(pcie_pkg::TLP_ERR_BYTE_EN),
                                $sformatf("len %0d qw %0b BE %04b/%04b", len, qw, l, f));
                end
            end
        end

        // 4-KB boundary
        foreach (klens[i]) begin
            for (int h = 0; h < 2; h++) begin
                t = mem_at(h ? pcie_pkg::TLP_MRD : pcie_pkg::TLP_MWR, h, klens[i], 1024 - klens[i]);
                send_expect(t, t.kind(), pcie_pkg::TLP_ERR_NONE, $sformatf("L%0d ends at page end", klens[i]));
                t = mem_at(h ? pcie_pkg::TLP_MWR : pcie_pkg::TLP_MRD, h, klens[i], 1024 - klens[i] + 1);
                send_expect(t, t.kind(), opt(pcie_pkg::TLP_ERR_4KB), $sformatf("L%0d crosses", klens[i]));
            end
        end
        t = mem_at(pcie_pkg::TLP_MRDLK, 0, 8, 1020);
        send_expect(t, pcie_pkg::TLP_MRDLK, opt(pcie_pkg::TLP_ERR_4KB), "MRdLk crosses");

        // Priority among optional checks
        t = tlp(pcie_pkg::TLP_CFGWR1);
        t.tc = 3'd2;
        t.hdr_dw[1][7:4] = 4'b0001;
        send_expect(t, pcie_pkg::TLP_CFGWR1, opt(pcie_pkg::TLP_ERR_IO_CFG), "TC and Last BE");
        t = mem_at(pcie_pkg::TLP_MWR, 1, 4, 1022);
        t.hdr_dw[1][3:0] = 4'b0101;
        send_expect(t, pcie_pkg::TLP_MWR, opt(pcie_pkg::TLP_ERR_BYTE_EN), "BE and 4 KB");
    endtask

endclass
