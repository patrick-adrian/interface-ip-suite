//==============================================================================
//  Function:     create_test
//  Description:  Maps the +TEST=<name> plusarg to a test object. Add one
//                entry per test class in tests/pcie_tlp_rx/.
//==============================================================================

function automatic pcie_tlp_rx_base_test create_test(string name, pcie_tlp_rx_env env);
    case (name)
        "pcie_tlp_rx_smoke_test":        begin pcie_tlp_rx_smoke_test        t = new(name, env); return t; end
        "pcie_tlp_rx_kinds_test":        begin pcie_tlp_rx_kinds_test        t = new(name, env); return t; end
        "pcie_tlp_rx_align_test":        begin pcie_tlp_rx_align_test        t = new(name, env); return t; end
        "pcie_tlp_rx_malformed_test":    begin pcie_tlp_rx_malformed_test    t = new(name, env); return t; end
        "pcie_tlp_rx_optional_test":     begin pcie_tlp_rx_optional_test     t = new(name, env); return t; end
        "pcie_tlp_rx_mps_test":          begin pcie_tlp_rx_mps_test          t = new(name, env); return t; end
        "pcie_tlp_rx_backpressure_test": begin pcie_tlp_rx_backpressure_test t = new(name, env); return t; end
        "pcie_tlp_rx_throughput_test":   begin pcie_tlp_rx_throughput_test   t = new(name, env); return t; end
        "pcie_tlp_rx_reset_test":        begin pcie_tlp_rx_reset_test        t = new(name, env); return t; end
        "pcie_tlp_rx_random_test":       begin pcie_tlp_rx_random_test       t = new(name, env); return t; end
        default:                         return null;
    endcase
endfunction
