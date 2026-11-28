//==============================================================================
//  Class:        pcie_tlp_rx_sink
//  Description:  Drives the DUT output TREADY: high with probability
//                ready_pct each cycle, or held low while hold_low is set.
//==============================================================================

class pcie_tlp_rx_sink;

    virtual pcie_tlp_rx_out_if vif;

    int unsigned ready_pct = 100;
    bit          hold_low  = 1'b0;

    function new(virtual pcie_tlp_rx_out_if vif);
        this.vif = vif;
    endfunction

    task run();
        fork
            forever begin
                vif.tready <= !hold_low && ($urandom_range(0, 99) < ready_pct);
                `IP_WAIT_CLK(vif);
            end
        join_none
    endtask

endclass
