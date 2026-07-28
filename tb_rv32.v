// tb_rv.v — Step 3 harness: watch registers get written by addi instructions.
`timescale 1ns/1ps

module tb_rv;
    reg         clk, reset;
    wire [31:0] imem_addr, imem_rdata;
    wire        dmem_we;
    wire [31:0] dmem_addr, dmem_wdata;
    wire [3:0]  dmem_be;
    wire [31:0] dmem_rdata;
    wire [31:0] pc_current;
    wire        halted;

    riscv_core dut(
        .clk(clk), .reset(reset),
        .imem_addr(imem_addr), .imem_rdata(imem_rdata),
        .dmem_we(dmem_we), .dmem_addr(dmem_addr),
        .dmem_wdata(dmem_wdata), .dmem_be(dmem_be),
        .dmem_rdata(dmem_rdata),
        .pc_current(pc_current), .halted(halted)
    );

    initial clk = 0;
    always #5 clk = ~clk;

    // Instruction memory
    reg [31:0] imem [0:255];
    integer k;
    initial begin
        for (k = 0; k < 256; k = k + 1) imem[k] = 32'h00000013; // nop
        imem[0] = 32'h00500093; // addi x1, x0, 5     -> x1 = 5
        imem[1] = 32'h00700113; // addi x2, x0, 7     -> x2 = 7
        imem[2] = 32'h00308193; // addi x3, x1, 3     -> x3 = x1+3 = 8
        imem[3] = 32'hFFF10213; // addi x4, x2, -1    -> x4 = x2-1 = 6
    end
    assign imem_rdata = imem[imem_addr[31:2]];
    assign dmem_rdata = 32'd0;

    initial begin
        $dumpfile("wave.vcd");
        $dumpvars(0, tb_rv);

        reset = 1;
        @(posedge clk); #1;
        reset = 0;

        // Run and print register state after each instruction executes.
        repeat (5) begin
            @(posedge clk); #1;
            $display("after pc=%0d: x1=%0d x2=%0d x3=%0d x4=%0d",
                pc_current - 4,
                dut.rf.regs[1], dut.rf.regs[2],
                dut.rf.regs[3], dut.rf.regs[4]);
        end

        $finish;
    end
endmodule
