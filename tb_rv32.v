
// tb_riscv_core.v — simulation harness (NOT hardware).
// Drives clk/reset, fakes instruction memory, dumps waveforms, prints state.

`timescale 1ns/1ps

module tb_riscv_core;

    // Signals connecting to the core
    reg         clk;
    reg         reset;
    wire [31:0] imem_addr;
    wire [31:0] imem_rdata;
    wire        dmem_we;
    wire [31:0] dmem_addr;
    wire [31:0] dmem_wdata;
    wire [3:0]  dmem_be;
    wire [31:0] dmem_rdata;
    wire [31:0] pc_current;
    wire        halted;

    // Instantiate the core (the Device Under Test)
    riscv_core dut(
        .clk(clk), .reset(reset),
        .imem_addr(imem_addr), .imem_rdata(imem_rdata),
        .dmem_we(dmem_we), .dmem_addr(dmem_addr),
        .dmem_wdata(dmem_wdata), .dmem_be(dmem_be),
        .dmem_rdata(dmem_rdata),
        .pc_current(pc_current), .halted(halted)
    );

    // --- Clock: toggle every 5ns => 10ns period ---
    initial clk = 0;
    always #5 clk = ~clk;

    // ---------------- Instruction memory ----------------
    // Word-addressed array holding our hand-assembled program.
    reg [31:0] imem [0:255];
    integer k;
    initial begin
        for (k = 0; k < 256; k = k + 1) imem[k] = 32'h00000013; // nop (addi x0,x0,0)
        imem[0] = 32'h00500093; // addi x1, x0, 5
        imem[1] = 32'h00700113; // addi x2, x0, 7
        imem[2] = 32'h002081B3; // add  x3, x1, x2
        imem[3] = 32'h40110233; // sub  x4, x2, x1
    end

    assign imem_rdata = imem[imem_addr[31:2]];
    // Data memory read not used yet
    assign dmem_rdata = 32'd0;



    // Helper to name the opcode for readable output
    task show_decode;
        begin
            $display("pc=%0d instr=0x%08h | op=%b rd=x%0d f3=%b rs1=x%0d rs2=x%0d f7=%b imm_i=%0d",
                dut.pc, dut.instr, dut.opcode, dut.rd, dut.funct3,
                dut.rs1, dut.rs2, dut.funct7, $signed(dut.imm_i));
        end
    endtask
 
    initial begin
        $dumpfile("wave.vcd");
        $dumpvars(0, tb_riscv_core);
 
        reset = 1;
        @(posedge clk); #1;
        reset = 0;
 
        // Print decode for the first several fetched instructions
        repeat (5) begin
            #1 show_decode;      // sample just after values settle
            @(posedge clk);
        end
 
        $finish;
    end

endmodule

