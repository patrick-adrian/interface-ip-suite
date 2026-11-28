//==============================================================================
//  Package:      axil_regbank_tb_cfg_pkg
//  File:         axil_regbank_tb_cfg_pkg.sv
//  Description:  DUT configuration under test, shared by the testbench top
//                (DUT parameters) and the reference model. Override the
//                geometry with defines (see CFG in block.mk).
//
//  Register map used by the testbench (i = register index):
//    i % 4 == 0, 1  RW     all bits software-writable
//    i % 4 == 2     MIXED  low half writable, high half from reg_hw_i
//    i % 4 == 3     RO     all bits from reg_hw_i
//==============================================================================

`ifndef AXIL_RB_DATA_W
  `define AXIL_RB_DATA_W 32
`endif
`ifndef AXIL_RB_NUM_REGS
  `define AXIL_RB_NUM_REGS 16
`endif
`ifndef AXIL_RB_ADDR_W
  `define AXIL_RB_ADDR_W 8
`endif

package axil_regbank_tb_cfg_pkg;

    localparam int unsigned DATA_W     = `AXIL_RB_DATA_W;
    localparam int unsigned NUM_REGS   = `AXIL_RB_NUM_REGS;
    localparam int unsigned ADDR_W     = `AXIL_RB_ADDR_W;
    localparam int unsigned DATA_BYTES = DATA_W / 8;

    typedef enum int {
        REG_RW,
        REG_MIXED,
        REG_RO
    } reg_kind_e;

    function automatic reg_kind_e reg_kind(int unsigned idx);
        case (idx % 4)
            2:       return REG_MIXED;
            3:       return REG_RO;
            default: return REG_RW;
        endcase
    endfunction

    function automatic logic [DATA_W-1:0] reg_write_mask(int unsigned idx);
        case (reg_kind(idx))
            REG_RW:    return '1;
            REG_MIXED: return {{(DATA_W/2){1'b0}}, {(DATA_W/2){1'b1}}};
            default:   return '0;
        endcase
    endfunction

    function automatic logic [DATA_W-1:0] reg_reset_val(int unsigned idx);
        logic [31:0] lo = 32'hC0DE_0000 | 32'(idx);
        logic [31:0] hi = 32'h5EED_0000 | 32'(idx);
        return DATA_W'({hi, lo});
    endfunction

    function automatic logic [NUM_REGS*DATA_W-1:0] gen_reset_val();
        logic [NUM_REGS*DATA_W-1:0] v;
        for (int unsigned i = 0; i < NUM_REGS; i++) v[i*DATA_W +: DATA_W] = reg_reset_val(i);
        return v;
    endfunction

    function automatic logic [NUM_REGS*DATA_W-1:0] gen_write_mask();
        logic [NUM_REGS*DATA_W-1:0] v;
        for (int unsigned i = 0; i < NUM_REGS; i++) v[i*DATA_W +: DATA_W] = reg_write_mask(i);
        return v;
    endfunction

    localparam logic [NUM_REGS*DATA_W-1:0] RESET_VAL  = gen_reset_val();
    localparam logic [NUM_REGS*DATA_W-1:0] WRITE_MASK = gen_write_mask();

endpackage
