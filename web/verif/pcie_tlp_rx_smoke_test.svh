//==============================================================================
//  Test:         pcie_tlp_rx_smoke_test
//  Intent:       One well-formed TLP of each common kind (memory read and
//                write in both header sizes, completions, configuration,
//                I/O, message with data), back to back with no backpressure:
//                a quick check that headers decode and payloads arrive.
//==============================================================================

class pcie_tlp_rx_smoke_test extends pcie_tlp_rx_base_test;

    function new(string name, pcie_tlp_rx_env env);
        super.new(name, env);
    endfunction

    virtual task body();
        env.cfg.idle_garbage = 0;

        send_expect(tlp(pcie_pkg::TLP_MWR, 0, 1),    pcie_pkg::TLP_MWR,    pcie_pkg::TLP_ERR_NONE);
        send_expect(tlp(pcie_pkg::TLP_MWR, 0, 4),    pcie_pkg::TLP_MWR,    pcie_pkg::TLP_ERR_NONE);
        send_expect(tlp(pcie_pkg::TLP_MWR, 1, 5),    pcie_pkg::TLP_MWR,    pcie_pkg::TLP_ERR_NONE);
        send_expect(tlp(pcie_pkg::TLP_MRD, 0, 16),   pcie_pkg::TLP_MRD,    pcie_pkg::TLP_ERR_NONE);
        send_expect(tlp(pcie_pkg::TLP_MRD, 1, 1),    pcie_pkg::TLP_MRD,    pcie_pkg::TLP_ERR_NONE);
        send_expect(tlp(pcie_pkg::TLP_CPLD, 0, 3),   pcie_pkg::TLP_CPLD,   pcie_pkg::TLP_ERR_NONE);
        send_expect(tlp(pcie_pkg::TLP_CPL),          pcie_pkg::TLP_CPL,    pcie_pkg::TLP_ERR_NONE);
        send_expect(tlp(pcie_pkg::TLP_CFGWR0),       pcie_pkg::TLP_CFGWR0, pcie_pkg::TLP_ERR_NONE);
        send_expect(tlp(pcie_pkg::TLP_CFGRD0),       pcie_pkg::TLP_CFGRD0, pcie_pkg::TLP_ERR_NONE);
        send_expect(tlp(pcie_pkg::TLP_IORD),         pcie_pkg::TLP_IORD,   pcie_pkg::TLP_ERR_NONE);
        send_expect(tlp(pcie_pkg::TLP_MSGD, 1, 2),   pcie_pkg::TLP_MSGD,   pcie_pkg::TLP_ERR_NONE);
    endtask

endclass
