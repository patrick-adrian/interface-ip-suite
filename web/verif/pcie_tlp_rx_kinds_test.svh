//==============================================================================
//  Test:         pcie_tlp_rx_kinds_test
//  Intent:       Every one of the 256 Fmt/Type combinations decodes to the
//                kind the specification's encoding table gives
//                ("Fmt[2:0] and Type[4:0] Field Encodings"): defined
//                combinations parse without error, Fmt = 100b is reported
//                as a TLP Prefix, and every other combination is reported
//                as an undefined Fmt/Type. The expected kind comes from the
//                table below, typed from the specification.
//==============================================================================

class pcie_tlp_rx_kinds_test extends pcie_tlp_rx_base_test;

    function new(string name, pcie_tlp_rx_env env);
        super.new(name, env);
    endfunction

    // Fmt/Type table of PCI Express Base Specification Revision 6.0, Non-Flit
    // Mode. Returns TLP_UNDEF for combinations the table does not define,
    // and for the deprecated TCfgRd (Fmt 000b, Type 1_1011), which a
    // receiver without Trusted Configuration Space treats as Malformed.
    static function tlp_kind_e spec_kind(logic [2:0] fmt, logic [4:0] t);
        if (fmt == 3'b100) return pcie_pkg::TLP_PREFIX;
        if (t[4:3] == 2'b10) begin                              // Msg / MsgD, any routing
            if (fmt == 3'b001) return pcie_pkg::TLP_MSG;
            if (fmt == 3'b011) return pcie_pkg::TLP_MSGD;
            return pcie_pkg::TLP_UNDEF;
        end
        case ({fmt, t})
            {3'b000, 5'b00000}, {3'b001, 5'b00000}: return pcie_pkg::TLP_MRD;
            {3'b000, 5'b00001}, {3'b001, 5'b00001}: return pcie_pkg::TLP_MRDLK;
            {3'b010, 5'b00000}, {3'b011, 5'b00000}: return pcie_pkg::TLP_MWR;
            {3'b000, 5'b00010}:                     return pcie_pkg::TLP_IORD;
            {3'b010, 5'b00010}:                     return pcie_pkg::TLP_IOWR;
            {3'b000, 5'b00100}:                     return pcie_pkg::TLP_CFGRD0;
            {3'b010, 5'b00100}:                     return pcie_pkg::TLP_CFGWR0;
            {3'b000, 5'b00101}:                     return pcie_pkg::TLP_CFGRD1;
            {3'b010, 5'b00101}:                     return pcie_pkg::TLP_CFGWR1;
            {3'b000, 5'b01010}:                     return pcie_pkg::TLP_CPL;
            {3'b010, 5'b01010}:                     return pcie_pkg::TLP_CPLD;
            {3'b000, 5'b01011}:                     return pcie_pkg::TLP_CPLLK;
            {3'b010, 5'b01011}:                     return pcie_pkg::TLP_CPLDLK;
            {3'b010, 5'b01100}, {3'b011, 5'b01100}: return pcie_pkg::TLP_FETCHADD;
            {3'b010, 5'b01101}, {3'b011, 5'b01101}: return pcie_pkg::TLP_SWAP;
            {3'b010, 5'b01110}, {3'b011, 5'b01110}: return pcie_pkg::TLP_CAS;
            {3'b010, 5'b11011}, {3'b011, 5'b11011}: return pcie_pkg::TLP_DMWR;
            default:                                return pcie_pkg::TLP_UNDEF;
        endcase
    endfunction

    virtual task body();
        pcie_tlp_txn t;
        tlp_kind_e   k;
        tlp_err_e    e;

        for (int f = 0; f < 8; f++) begin
            for (int ty = 0; ty < 32; ty++) begin
                k = spec_kind(3'(f), 5'(ty));
                if (k == pcie_pkg::TLP_PREFIX || k == pcie_pkg::TLP_UNDEF) begin
                    // Start from a well-formed TLP of the same header size.
                    t = tlp(f[1] ? pcie_pkg::TLP_MWR : pcie_pkg::TLP_MRD, f[0], 1);
                    e = (k == pcie_pkg::TLP_PREFIX) ? pcie_pkg::TLP_ERR_PREFIX : pcie_pkg::TLP_ERR_FMT_TYPE;
                end else begin
                    t = tlp(k, f[0], (k == pcie_pkg::TLP_CAS) ? 2 : 1);
                    e = pcie_pkg::TLP_ERR_NONE;
                end
                t.set_fmt_type(3'(f), 5'(ty));
                t.td = $urandom_range(0, 1);
                send_expect(t, k, e, $sformatf("fmt=%03b type=%05b", f, ty));
            end
        end
    endtask

endclass
