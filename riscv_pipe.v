// riscv_pipe.v — RV32IM, classic 5-stage pipeline: IF -> ID -> EX -> MEM -> WB.
//
// Same module name and ports as the single-cycle riscv_core.v, so soc.v and
// all testbenches work unchanged:   make isa CORE_TOP=riscv_pipe.v
//
// Stages and what each one does
//   IF  : PC -> imem_addr; the instruction word is latched into IF/ID
//   ID  : decode, immediate, register-file read (with WB bypass),
//         load-use hazard detection
//   EX  : forwarding muxes, ALU, AGU, branch compare, jump/branch/trap
//         target and PC redirect, CSR access, mul/div (multi-cycle, stalls)
//   MEM : data memory access (store lanes, load extend) via the LSU
//   WB  : register-file write, ebreak halt
//
// Pipeline registers: ifid_*, idex_*, exmem_*, memwb_*. Every stage has a
// valid bit; an instruction with valid = 0 is a bubble and has no side
// effects (no register write, no store, no CSR write, no trap, no halt).
//
// Flush / bubble clear ONLY the valid bits. The data and control fields are
// loaded every cycle the stage is not held, even for a squashed instruction:
// they then carry garbage, which is harmless because every side effect is
// gated by valid. This keeps the slow, late signals (ex_redirect, load_use,
// md_stall) off the load enables of ~150 flip-flops: they drive a few valid
// bits instead, which keeps the EX -> redirect path short.
//
// Hazards
//   data    : forwarding EX/MEM -> EX and MEM/WB -> EX, plus WB -> ID bypass
//             (register file write and read in the same cycle).
//             Load-use: a load's data only exists after MEM, so an
//             instruction that needs it right behind the load stalls one
//             cycle in ID (one bubble is inserted into EX).
//   control : branches, jal, jalr, ecall/ebreak, mret and fence.i are
//             resolved in EX. The two younger instructions (in IF and ID)
//             were fetched from the wrong path and are flushed: 2 cycles
//             lost per taken branch / jump.
//   mul/div : the unit takes ~34 cycles. While it runs, IF, ID and EX hold
//             and bubbles go into MEM; older instructions in MEM/WB finish.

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
    localparam OP=7'b0110011, OP_IMM=7'b0010011, LOAD=7'b0000011,
               STORE=7'b0100011, BRANCH=7'b1100011, JAL=7'b1101111,
               JALR=7'b1100111, LUI=7'b0110111, AUIPC=7'b0010111,
               SYSTEM=7'b1110011, MISC_MEM=7'b0001111;

    // ================= HAZARD CONTROL (declared early) =================
    wire        ex_redirect;   // EX changes the control flow -> flush IF/ID, ID/EX
    wire [31:0] ex_target;     // ... to this address
    wire        md_stall;      // mul/div still running in EX -> hold IF, ID, EX
    wire        load_use;      // ID needs the result of the load in EX -> hold IF, ID
    wire        stall = md_stall | load_use;   // front end (PC, IF/ID) holds

    // =====================================================================
    // IF — instruction fetch
    // =====================================================================
    reg  [31:0] pc;
    always @(posedge clk) begin
        if (reset)            pc <= 32'd0;
        else if (ex_redirect) pc <= ex_target;     // branch/jump/trap from EX
        else if (!stall)      pc <= pc + 32'd4;    // sequential fetch
    end
    assign imem_addr  = pc;
    assign pc_current = pc;

    // ---------------- IF/ID ----------------
    reg        ifid_valid;
    reg [31:0] ifid_pc, ifid_instr;
    always @(posedge clk) begin
        if (reset)            ifid_valid <= 1'b0;
        else if (ex_redirect) ifid_valid <= 1'b0;  // wrong-path instruction: squash
        else if (!stall)      ifid_valid <= 1'b1;  // (stall: hold)
    end
    always @(posedge clk) begin                    // fields: no reset, no flush
        if (!stall) begin
            ifid_pc    <= pc;
            ifid_instr <= imem_rdata;
        end
    end

    // =====================================================================
    // ID — decode, register read
    // =====================================================================
    wire [31:0] instr  = ifid_instr;
    wire [6:0]  opcode = instr[6:0];
    wire [4:0]  id_rd  = instr[11:7];
    wire [2:0]  funct3 = instr[14:12];
    wire [4:0]  id_rs1 = instr[19:15];
    wire [4:0]  id_rs2 = instr[24:20];
    wire [6:0]  funct7 = instr[31:25];

    wire is_rtype  = (opcode == OP);
    wire is_muldiv = is_rtype & (funct7 == 7'b0000001);
    wire is_alu_r  = is_rtype & ~is_muldiv;
    wire is_op_imm = (opcode == OP_IMM);
    wire is_load   = (opcode == LOAD);
    wire is_store  = (opcode == STORE);
    wire is_branch = (opcode == BRANCH);
    wire is_jal    = (opcode == JAL);
    wire is_jalr   = (opcode == JALR);
    wire is_lui    = (opcode == LUI);
    wire is_auipc  = (opcode == AUIPC);
    wire is_system = (opcode == SYSTEM);
    wire is_csr    = is_system & (funct3 != 3'b000);
    wire is_priv   = is_system & (funct3 == 3'b000);
    wire is_ecall  = is_priv & (instr[31:20] == 12'h000);
    wire is_ebreak = is_priv & (instr[31:20] == 12'h001);
    wire is_mret   = is_priv & (instr[31:20] == 12'h302);
    // fence.i: later instructions may have been fetched before an older store
    // changed them (self-modifying code) -> refetch everything after it.
    wire is_fencei = (opcode == MISC_MEM) & (funct3 == 3'b001);

    wire [31:0] id_imm;
    imm_gen ig(.instr(instr), .imm(id_imm));

    wire alu_src = is_op_imm | is_load | is_store | is_jalr | is_lui | is_auipc;
    wire [1:0] alu_ctl = is_alu_r  ? 2'b10 :
                         is_op_imm ? 2'b11 : 2'b00;
    wire [3:0] id_alu_op;
    alu_control actl(.alu_ctl(alu_ctl), .funct3(funct3), .funct7(funct7), .alu_op(id_alu_op));

    wire id_reg_we = is_alu_r | is_op_imm | is_load | is_jal | is_jalr |
                     is_lui | is_auipc | is_csr | is_muldiv;

    // ---- register file: read here (ID), written by WB ----
    wire        wb_we;
    wire [4:0]  wb_rd;
    wire [31:0] wb_data;
    wire [31:0] rf_rdata1, rf_rdata2;
    regfile rf(.clk(clk), .we(wb_we), .rs1(id_rs1), .rs2(id_rs2), .rd(wb_rd),
               .wdata(wb_data), .rdata1(rf_rdata1), .rdata2(rf_rdata2));

    // WB -> ID bypass: the register file is written at the END of this cycle,
    // so an instruction in ID reading the same register would see the old
    // value. Take the value that WB is about to write instead.
    wire [31:0] id_rs1_val = (wb_we && wb_rd != 5'd0 && wb_rd == id_rs1) ? wb_data : rf_rdata1;
    wire [31:0] id_rs2_val = (wb_we && wb_rd != 5'd0 && wb_rd == id_rs2) ? wb_data : rf_rdata2;

    // ---------------- ID/EX ----------------
    reg        idex_valid;
    reg [31:0] idex_pc, idex_rs1_val, idex_rs2_val, idex_imm;
    reg [4:0]  idex_rs1, idex_rs2, idex_rd;
    reg [3:0]  idex_alu_op;
    reg [2:0]  idex_funct3;
    reg [11:0] idex_csr_addr;
    reg        idex_alu_src, idex_is_lui, idex_is_auipc, idex_reg_we,
               idex_mem_read, idex_mem_write, idex_is_branch, idex_is_jal,
               idex_is_jalr, idex_is_csr, idex_is_muldiv, idex_is_ecall,
               idex_is_ebreak, idex_is_mret, idex_is_fencei;
    always @(posedge clk) begin
        if (reset)          idex_valid <= 1'b0;
        else if (!md_stall) idex_valid <= ifid_valid & ~ex_redirect & ~load_use;  // bubble
    end                                                // (md_stall: hold, mul/div in EX)
    always @(posedge clk) begin                    // fields: only md_stall holds them
        if (!md_stall) begin
            idex_pc        <= ifid_pc;
            idex_rs1_val   <= id_rs1_val;
            idex_rs2_val   <= id_rs2_val;
            idex_imm       <= id_imm;
            idex_rs1       <= id_rs1;
            idex_rs2       <= id_rs2;
            idex_rd        <= id_rd;
            idex_alu_op    <= id_alu_op;
            idex_funct3    <= funct3;
            idex_csr_addr  <= instr[31:20];
            idex_alu_src   <= alu_src;
            idex_is_lui    <= is_lui;
            idex_is_auipc  <= is_auipc;
            idex_reg_we    <= id_reg_we;
            idex_mem_read  <= is_load;
            idex_mem_write <= is_store;
            idex_is_branch <= is_branch;
            idex_is_jal    <= is_jal;
            idex_is_jalr   <= is_jalr;
            idex_is_csr    <= is_csr;
            idex_is_muldiv <= is_muldiv;
            idex_is_ecall  <= is_ecall;
            idex_is_ebreak <= is_ebreak;
            idex_is_mret   <= is_mret;
            idex_is_fencei <= is_fencei;
        end
    end

    // Load-use hazard: the instruction in EX is a load whose destination the
    // instruction in ID reads. The data only exists at the end of MEM, too late
    // to forward into EX next cycle, so hold ID for one cycle (bubble into EX);
    // after that the load is in WB and MEM/WB -> EX forwarding supplies it.
    // (Checked against both rs fields even if the instruction does not use
    // rs2: occasionally one unneeded bubble, never a wrong result.)
    assign load_use = ifid_valid & idex_valid & idex_mem_read & (idex_rd != 5'd0) &
                      ((idex_rd == id_rs1) | (idex_rd == id_rs2));

    // =====================================================================
    // EX — execute
    // =====================================================================
    // ---- forwarding: newest value of rs1/rs2 ----
    reg        exmem_valid, exmem_reg_we, exmem_mem_read;
    reg [4:0]  exmem_rd;
    reg [31:0] exmem_result;
    reg        memwb_valid, memwb_reg_we;
    reg [4:0]  memwb_rd;
    reg [31:0] memwb_result;

    // EX/MEM holds a finished result, except for a load (its data comes later;
    // the load-use stall guarantees nobody needs it from here).
    wire fwd_mem = exmem_valid & exmem_reg_we & ~exmem_mem_read & (exmem_rd != 5'd0);
    wire fwd_wb  = memwb_valid & memwb_reg_we & (memwb_rd != 5'd0);

    wire [31:0] ex_rs1 = (fwd_mem && exmem_rd == idex_rs1) ? exmem_result :
                         (fwd_wb  && memwb_rd == idex_rs1) ? memwb_result : idex_rs1_val;
    wire [31:0] ex_rs2 = (fwd_mem && exmem_rd == idex_rs2) ? exmem_result :
                         (fwd_wb  && memwb_rd == idex_rs2) ? memwb_result : idex_rs2_val;

    // ---- ALU ----
    wire [31:0] alu_a = idex_is_lui  ? 32'd0    : ex_rs1;
    wire [31:0] alu_b = idex_alu_src ? idex_imm : ex_rs2;
    wire [31:0] alu_result;
    /* verilator lint_off PINCONNECTEMPTY */
    alu a0(.a(alu_a), .b(alu_b), .alu_op(idex_alu_op), .result(alu_result), .zero());
    /* verilator lint_on PINCONNECTEMPTY */

    // ---- effective address (AGU or ALU, same switch as riscv_core.v) ----
    wire [31:0] mem_addr, jalr_target;
`ifdef NO_AGU
    assign mem_addr    = alu_result;
    assign jalr_target = (ex_rs1 + idex_imm) & ~32'd1;
`else
    wire [31:0] agu_addr;
    agu ag(.base(ex_rs1), .offset(idex_imm), .addr(agu_addr));
    assign mem_addr    = agu_addr;
    assign jalr_target = agu_addr & ~32'd1;
`endif

    // ---- branch / jump targets ----
    wire [31:0] ex_pc_plus4  = idex_pc + 32'd4;
    wire [31:0] ex_pc_imm    = idex_pc + idex_imm;
    wire        branch_take;
    branch_unit bu(.funct3(idex_funct3), .rs1(ex_rs1), .rs2(ex_rs2), .take(branch_take));

    // ---- CSR file + traps (all CSR effects happen in EX, in program order) ----
    wire [31:0] csr_rdata, mtvec_out, mepc_out;
    wire ex_trap  = idex_valid & (idex_is_ecall | idex_is_ebreak);
    wire ex_mret  = idex_valid & idex_is_mret;
    wire [31:0] trap_cause = idex_is_ecall ? 32'd11 : 32'd3;   // ecall : ebreak
    wire [1:0]  csr_cmd    = idex_funct3[1:0];
    wire [31:0] csr_wval   = idex_funct3[2] ? {27'b0, idex_rs1} : ex_rs1;  // zimm : rs1
    csr csr0(
        .clk(clk), .reset(reset),
        .csr_en(idex_valid & idex_is_csr), .csr_addr(idex_csr_addr), .csr_cmd(csr_cmd),
        .csr_wval(csr_wval), .csr_rdata(csr_rdata),
        .trap(ex_trap), .trap_cause(trap_cause), .trap_pc(idex_pc), .trap_val(32'd0),
        .mret(ex_mret), .mtvec_out(mtvec_out), .mepc_out(mepc_out)
    );

    // ---- PC redirect: decided here, flushes the 2 younger instructions ----
    wire ex_take = idex_is_jal | idex_is_jalr | (idex_is_branch & branch_take);
    assign ex_redirect = idex_valid & (ex_take | idex_is_ecall | idex_is_ebreak |
                                       idex_is_mret | idex_is_fencei);
    assign ex_target = ex_trap               ? mtvec_out   :
                       idex_is_mret          ? mepc_out    :
                       idex_is_jalr          ? jalr_target :
                       (idex_is_jal | (idex_is_branch & branch_take)) ? ex_pc_imm :
                                               ex_pc_plus4;   // fence.i: refetch next

    // ---- mul/div (multi-cycle): EX holds until done ----
    wire [31:0] md_result;
    wire        md_busy, md_done;
    reg         md_started;
    wire ex_is_md = idex_valid & idex_is_muldiv;
    wire md_start = ex_is_md & ~md_started & ~md_busy & ~md_done;
    always @(posedge clk) begin
        if (reset)         md_started <= 1'b0;
        else if (md_done)  md_started <= 1'b0;
        else if (md_start) md_started <= 1'b1;
    end
    muldiv md(.clk(clk), .reset(reset), .start(md_start), .op(idex_funct3),
              .a(ex_rs1), .b(ex_rs2),
              .result(md_result), .busy(md_busy), .done(md_done));
    assign md_stall = ex_is_md & ~md_done;

    // ---- EX result (what will be written to rd, except for loads) ----
    wire [31:0] ex_result = (idex_is_jal | idex_is_jalr) ? ex_pc_plus4 :
                            idex_is_auipc                ? ex_pc_imm   :
                            idex_is_csr                  ? csr_rdata   :
                            idex_is_muldiv               ? md_result   :
                                                           alu_result;

    // ---------------- EX/MEM ----------------
    reg [31:0] exmem_addr, exmem_store_data;
    reg [2:0]  exmem_funct3;
    reg        exmem_mem_write, exmem_is_ebreak;
    always @(posedge clk) begin
        if (reset) exmem_valid <= 1'b0;
        else       exmem_valid <= idex_valid & ~md_stall;   // EX not finished: bubble
    end
    always @(posedge clk) begin                    // fields: loaded every cycle
        exmem_result     <= ex_result;
        exmem_addr       <= mem_addr;
        exmem_store_data <= ex_rs2;
        exmem_rd         <= idex_rd;
        exmem_funct3     <= idex_funct3;
        exmem_reg_we     <= idex_reg_we;
        exmem_mem_read   <= idex_mem_read;
        exmem_mem_write  <= idex_mem_write;
        exmem_is_ebreak  <= idex_is_ebreak;
    end

    // =====================================================================
    // MEM — data memory
    // =====================================================================
    wire [31:0] load_result;
    wire        mem_we = exmem_valid & exmem_mem_write;
    lsu ls(.funct3(exmem_funct3), .addr(exmem_addr), .store_data(exmem_store_data),
           .mem_read(exmem_mem_read), .mem_write(mem_we), .mem_rdata(dmem_rdata),
           .be(dmem_be), .mem_wdata(dmem_wdata), .load_result(load_result));
    assign dmem_addr = exmem_addr;
    assign dmem_we   = mem_we;

    wire [31:0] mem_result = exmem_mem_read ? load_result : exmem_result;

    // ---------------- MEM/WB ----------------
    reg memwb_is_ebreak;
    always @(posedge clk) begin
        if (reset) memwb_valid <= 1'b0;
        else       memwb_valid <= exmem_valid;
    end
    always @(posedge clk) begin                    // fields: loaded every cycle
        memwb_result    <= mem_result;
        memwb_rd        <= exmem_rd;
        memwb_reg_we    <= exmem_reg_we;
        memwb_is_ebreak <= exmem_is_ebreak;
    end

    // =====================================================================
    // WB — write back
    // =====================================================================
    assign wb_we   = memwb_valid & memwb_reg_we;
    assign wb_rd   = memwb_rd;
    assign wb_data = memwb_result;

    // Halt when ebreak reaches WB: by then every older instruction has
    // written its result, so the register file is complete for the testbench.
    reg halted_r;
    always @(posedge clk) begin
        if (reset) halted_r <= 1'b0;
        else if (memwb_valid & memwb_is_ebreak) halted_r <= 1'b1;
    end
    assign halted = halted_r;
endmodule
