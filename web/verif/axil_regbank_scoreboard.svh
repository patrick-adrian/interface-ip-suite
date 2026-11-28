//==============================================================================
//  Class:        axil_regbank_scoreboard
//  Description:  Checks every monitored AXI4-Lite response against
//                axil_regbank_model, and the hardware-side interface
//                (reg_q_o, reg_wr_o, reg_rd_o) against the same model.
//
//  Ordering: transactions arrive in the order the DUT produced responses
//  (axil_monitor::resp_mbx). The DUT samples read data in the cycle a read
//  fires, before a write firing in the same cycle takes effect; the monitor
//  publishes same-cycle reads before writes, so in-order processing matches
//  the specified behavior.
//==============================================================================

class axil_regbank_scoreboard;

    mailbox #(axil_txn)         resp_mbx;
    virtual axil_regbank_hw_if  hw_vif;
    axil_regbank_model          model;
    axil_regbank_cov            cov;

    int unsigned                num_processed;
    int unsigned                num_writes;
    int unsigned                num_reads;
    int unsigned                num_slverr;

    protected int unsigned      wr_pulses[NUM_REGS];
    protected int unsigned      rd_pulses[NUM_REGS];
    protected longint           last_wr_cycle[NUM_REGS];
    protected longint           last_rd_cycle[NUM_REGS];

    function new(mailbox #(axil_txn) resp_mbx, virtual axil_regbank_hw_if hw_vif,
                 axil_regbank_model model, axil_regbank_cov cov);
        this.resp_mbx = resp_mbx;
        this.hw_vif   = hw_vif;
        this.model    = model;
        this.cov      = cov;
        foreach (last_wr_cycle[i]) begin
            last_wr_cycle[i] = -10;
            last_rd_cycle[i] = -10;
            wr_pulses[i]     = 0;
            rd_pulses[i]     = 0;
        end
    endfunction

    task run();
        fork
            process_txns();
            count_pulses();
        join_none
    endtask

    protected task process_txns();
        axil_txn t;
        forever begin
            resp_mbx.get(t);
            check(t);
        end
    endtask

    protected task count_pulses();
        forever begin
            `IP_WAIT_CLK(hw_vif);
            for (int unsigned i = 0; i < NUM_REGS; i++) begin
                if (hw_vif.cb.reg_wr[i]) wr_pulses[i]++;
                if (hw_vif.cb.reg_rd[i]) rd_pulses[i]++;
            end
        end
    endtask

    protected function void check(axil_txn t);
        logic [1:0]        exp_resp;
        logic [DATA_W-1:0] exp_data;
        int unsigned       idx;
        bit                hit;
        string             what;

        hit = model.decode(t.addr, idx);
        model.predict(t, exp_resp, exp_data);
        cov.sample(t, hit, idx);
        num_processed++;

        what = t.convert2string();
        void'(ip_report::check(t.resp === exp_resp, "SB",
              $sformatf("%s: expected resp %s", what, axil_resp_name(exp_resp))));
        if (t.resp == AXIL_SLVERR) num_slverr++;

        if (t.kind == AXIL_READ) begin
            num_reads++;
            // Read data must match the model; for SLVERR the block specifies 0.
            void'(ip_report::check(t.data[DATA_W-1:0] === exp_data, "SB",
                  $sformatf("%s: expected data %h", what, exp_data)));
            if (hit) begin
                if (last_wr_cycle[idx] == longint'(t.resp_valid_cycle) - 1)
                    cov.cp_hazard.sample("READ_AFTER_WRITE_NEXT_CYCLE");
                last_rd_cycle[idx] = longint'(t.resp_valid_cycle);
            end
        end else begin
            num_writes++;
            if (hit) begin
                if (last_rd_cycle[idx] == longint'(t.resp_valid_cycle))
                    cov.cp_hazard.sample("READ_WRITE_SAME_CYCLE");
                last_wr_cycle[idx] = longint'(t.resp_valid_cycle);
            end
        end
        ip_report::info("SB", {"checked ", what}, IP_DEBUG);
    endfunction

    // Hardware-side checks. Only meaningful while the bus is idle (called by
    // the environment after wait_idle()). DUT outputs are read through the
    // clocking block, never directly (docs/verification_strategy.md).
    function void check_hw_state();
        for (int unsigned i = 0; i < NUM_REGS; i++) begin
            void'(ip_report::check(hw_vif.cb.reg_q[i] === model.value(i), "SB_HW",
                  $sformatf("reg_q_o[%0d] = %h, expected %h", i, hw_vif.cb.reg_q[i], model.value(i))));
            void'(ip_report::check(wr_pulses[i] == model.wr_count[i], "SB_HW",
                  $sformatf("reg_wr_o[%0d] pulsed %0d times, expected %0d", i, wr_pulses[i], model.wr_count[i])));
            void'(ip_report::check(rd_pulses[i] == model.rd_count[i], "SB_HW",
                  $sformatf("reg_rd_o[%0d] pulsed %0d times, expected %0d", i, rd_pulses[i], model.rd_count[i])));
        end
    endfunction

    function void report();
        $display("Scoreboard: %0d transactions checked (%0d writes, %0d reads, %0d SLVERR)",
                 num_processed, num_writes, num_reads, num_slverr);
    endfunction

endclass
