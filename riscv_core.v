// riscv_core.v — Step 8: adds the M extension (mul/div/rem) via a multi-cycle
// muldiv unit, with a STALL mechanism. When an M instruction executes, the PC
// freezes and the core holds until the muldiv unit signals done.

module riscv_core(
    input             clk,
    input             reset,
    output     [31:0] imem_addr,
    input      [31:0] imem_rdata,
    output            dmem_we,
    output     [31:0] dmem_addr,
    output     [31:0] dmem_wdata,
    output     [3:0]  dmem_be,
    input      [31:0] dmem_rdata,
    output     [31:0] pc_current,
    output            halted
);
    // ================= STALL =================
    // Declared early because fetch/PC update depend on it.
    wire stall;

    // ================= FETCH =================
    reg  [31:0] pc;
    wire [31:0] pc_plus4 = pc + 32'd4;
    wire [31:0] next_pc;
    always @(posedge clk) begin
        if (reset)      pc <= 32'd0;
        else if (stall) pc <= pc;        // FREEZE the PC while stalled
        else            pc <= next_pc;
    end

    assign imem_addr  = pc;
    assign pc_current = pc;

    wire [31:0] instr = imem_rdata;

    // ================= DECODE =================
    wire [6:0] opcode = instr[6:0];
    wire [4:0] rd     = instr[11:7];
    wire [2:0] funct3 = instr[14:12];
    wire [4:0] rs1    = instr[19:15];
    wire [4:0] rs2    = instr[24:20];
    wire [6:0] funct7 = instr[31:25];
    wire [11:0] csr_addr = instr[31:20];

    localparam OP=7'b0110011, OP_IMM=7'b0010011, LOAD=7'b0000011,
               STORE=7'b0100011, BRANCH=7'b1100011, JAL=7'b1101111,
               JALR=7'b1100111, LUI=7'b0110111, AUIPC=7'b0010111,
               SYSTEM=7'b1110011;

    wire is_rtype  = (opcode==OP);
    // M extension: R-type with funct7 == 0000001
    wire is_muldiv = is_rtype & (funct7 == 7'b0000001);
    wire is_alu_r  = is_rtype & ~is_muldiv;   // ordinary R-type

    wire is_op_imm = (opcode==OP_IMM);
    wire is_load   = (opcode==LOAD);
    wire is_store  = (opcode==STORE);
    wire is_branch = (opcode==BRANCH);
    wire is_jal    = (opcode==JAL);
    wire is_jalr   = (opcode==JALR);
    wire is_lui    = (opcode==LUI);
    wire is_auipc  = (opcode==AUIPC);
    wire is_system = (opcode==SYSTEM);

    wire is_csr    = is_system & (funct3 != 3'b000);
    wire is_priv   = is_system & (funct3 == 3'b000);
    wire is_ecall  = is_priv & (instr[31:20]==12'h000);
    wire is_ebreak = is_priv & (instr[31:20]==12'h001);
    wire is_mret   = is_priv & (instr[31:20]==12'h302);

    // ================= IMMEDIATE =================
    wire [31:0] imm;
    imm_gen ig(.instr(instr), .imm(imm));

    // ================= CONTROL =================
    wire alu_src = is_op_imm | is_load | is_store | is_jalr | is_lui | is_auipc;
    wire [1:0] alu_ctl = is_alu_r  ? 2'b10 :
                         is_op_imm ? 2'b11 : 2'b00;
    wire mem_read  = is_load;
    wire mem_write = is_store;

    wire [1:0] csr_cmd = is_csr ? funct3[1:0] : 2'b00;
    wire csr_use_imm = funct3[2];

    // ================= REGISTER FILE =================
    wire [31:0] reg_rdata1, reg_rdata2, wb_data;
    // Register write is GATED by stall: only commit when not stalled,
    // so an M instruction writes back exactly once, at completion.
    wire reg_we_raw = is_alu_r | is_op_imm | is_load | is_jal | is_jalr |
                      is_lui | is_auipc | is_csr | is_muldiv;
    wire reg_we = reg_we_raw & ~stall;

    regfile rf(.clk(clk), .we(reg_we), .rs1(rs1), .rs2(rs2), .rd(rd),
               .wdata(wb_data), .rdata1(reg_rdata1), .rdata2(reg_rdata2));

    wire [31:0] csr_wval = csr_use_imm ? {27'b0, rs1} : reg_rdata1;

    // ================= ALU =================
    wire [3:0] alu_op;
    alu_control actl(.alu_ctl(alu_ctl), .funct3(funct3), .funct7(funct7), .alu_op(alu_op));
    wire [31:0] alu_a = is_lui ? 32'd0 : reg_rdata1;
    wire [31:0] alu_b = alu_src ? imm : reg_rdata2;
    wire [31:0] alu_result; wire alu_zero;
    alu a0(.a(alu_a), .b(alu_b), .alu_op(alu_op), .result(alu_result), .zero(alu_zero));

    // ================= MULDIV (multi-cycle, stalls the core) =================
    wire [31:0] md_result;
    wire        md_busy, md_done;
    reg         md_started;   // ensures we pulse start only once per instruction

    // Start when we see an M instruction that hasn't been started yet.
    wire md_start = is_muldiv & ~md_started & ~md_busy & ~md_done;

    always @(posedge clk) begin
        if (reset) md_started <= 1'b0;
        else if (md_done) md_started <= 1'b0;      // clear when finished
        else if (md_start) md_started <= 1'b1;     // mark as started
    end

    muldiv md(
        .clk(clk), .reset(reset),
        .start(md_start), .op(funct3),
        .a(reg_rdata1), .b(reg_rdata2),
        .result(md_result), .busy(md_busy), .done(md_done)
    );

    // STALL: hold the whole core while an M instruction is in flight
    // (from the cycle we start until the cycle it completes).
    assign stall = is_muldiv & ~md_done;

    // ================= CSR =================
    wire [31:0] csr_rdata, mtvec_out, mepc_out;
    wire        trap      = (is_ecall | is_ebreak) & ~stall;
    wire [31:0] trap_cause= is_ecall ? 32'd11 : is_ebreak ? 32'd3 : 32'd0;
    wire [31:0] trap_pc   = pc;
    csr csr0(
        .clk(clk), .reset(reset),
        .csr_en(is_csr & ~stall), .csr_addr(csr_addr), .csr_cmd(csr_cmd),
        .csr_wval(csr_wval), .csr_rdata(csr_rdata),
        .trap(trap), .trap_cause(trap_cause), .trap_pc(trap_pc), .trap_val(32'd0),
        .mret(is_mret & ~stall), .mtvec_out(mtvec_out), .mepc_out(mepc_out)
    );

    // ================= TARGETS & PC MUX =================
    wire [31:0] pc_plus_imm = pc + imm;
    // ================= EFFECTIVE ADDRESS (AGU or ALU) =================
    // Build-time switch, so both architectures can be compared:
    //   default : dedicated AGU (agu.v), rs1 + imm, shared by loads, stores, jalr
    //   NO_AGU  : baseline, address from the ALU, separate jalr adder
    // (make ... AGU=0 defines NO_AGU for simulation, lint and LibreLane)
    wire [31:0] mem_addr;
    wire [31:0] jalr_target;
`ifdef NO_AGU
    assign mem_addr    = alu_result;
    assign jalr_target = (reg_rdata1 + imm) & ~32'd1;
`else
    // The ALU still computes the same sum for loads/stores, but nobody uses it.
    wire [31:0] agu_addr;
    agu ag(.base(reg_rdata1), .offset(imm), .addr(agu_addr));
    assign mem_addr    = agu_addr;
    assign jalr_target = agu_addr & ~32'd1;
`endif
    wire branch_take;
    branch_unit bu(.funct3(funct3), .rs1(reg_rdata1), .rs2(reg_rdata2), .take(branch_take));
    wire take_branch = is_branch & branch_take;
    assign next_pc = trap                   ? mtvec_out   :
                     is_mret                 ? mepc_out    :
                     is_jalr                 ? jalr_target :
                     (is_jal | take_branch)  ? pc_plus_imm :
                                               pc_plus4;

    // ================= LOAD/STORE =================
    wire [31:0] load_result;
    lsu ls(.funct3(funct3), .addr(mem_addr), .store_data(reg_rdata2),
           .mem_read(mem_read), .mem_write(mem_write & ~stall), .mem_rdata(dmem_rdata),
           .be(dmem_be), .mem_wdata(dmem_wdata), .load_result(load_result));
    assign dmem_addr = mem_addr;
    assign dmem_we   = mem_write & ~stall;   // don't repeat stores while stalled

    // ================= WRITEBACK MUX =================
    // 000=ALU 001=load 010=pc+4 011=pc+imm 100=csr 101=muldiv
    wire [2:0] wb_sel = is_load           ? 3'b001 :
                        (is_jal|is_jalr)  ? 3'b010 :
                        is_auipc          ? 3'b011 :
                        is_csr            ? 3'b100 :
                        is_muldiv         ? 3'b101 : 3'b000;
    assign wb_data = (wb_sel==3'b001) ? load_result :
                     (wb_sel==3'b010) ? pc_plus4    :
                     (wb_sel==3'b011) ? pc_plus_imm :
                     (wb_sel==3'b100) ? csr_rdata   :
                     (wb_sel==3'b101) ? md_result   :
                                        alu_result;

    // ================= HALT =================
    reg halted_r;
    always @(posedge clk) begin
        if (reset) halted_r <= 1'b0;
        else if (is_ebreak & ~stall) halted_r <= 1'b1;
    end
    assign halted = halted_r;
endmodule
