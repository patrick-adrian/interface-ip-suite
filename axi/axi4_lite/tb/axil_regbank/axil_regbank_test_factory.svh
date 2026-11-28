//==============================================================================
//  Function:     create_test
//  Description:  Maps the +TEST=<name> plusarg to a test object. Add one
//                entry per test class in tests/axil_regbank/.
//==============================================================================

function automatic axil_regbank_base_test create_test(string name, axil_regbank_env env);
    case (name)
        "axil_regbank_smoke_test":         begin axil_regbank_smoke_test        t = new(name, env); return t; end
        "axil_regbank_reset_test":         begin axil_regbank_reset_test        t = new(name, env); return t; end
        "axil_regbank_strobe_test":        begin axil_regbank_strobe_test       t = new(name, env); return t; end
        "axil_regbank_access_test":        begin axil_regbank_access_test       t = new(name, env); return t; end
        "axil_regbank_decode_test":        begin axil_regbank_decode_test       t = new(name, env); return t; end
        "axil_regbank_aw_w_skew_test":     begin axil_regbank_aw_w_skew_test    t = new(name, env); return t; end
        "axil_regbank_backpressure_test":  begin axil_regbank_backpressure_test t = new(name, env); return t; end
        "axil_regbank_throughput_test":    begin axil_regbank_throughput_test   t = new(name, env); return t; end
        "axil_regbank_random_test":        begin axil_regbank_random_test       t = new(name, env); return t; end
        default:                          return null;
    endcase
endfunction
