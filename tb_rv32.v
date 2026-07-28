// tb_rv.v — Step 4 harness: mixed R-type and I-type program.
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

    reg [31:0] imem [0:255];
    integer k;
    initial begin
        for (k=0;k<256;k=k+1) imem[k]=32'h00000013; // nop
        imem[0]=32'h00600093; // addi x1,x0,6
        imem[1]=32'h00A00113; // addi x2,x0,10
        imem[2]=32'h002081B3; // add  x3,x1,x2  ->16
        imem[3]=32'h40110233; // sub  x4,x2,x1  ->4
        imem[4]=32'h0020F2B3; // and  x5,x1,x2  ->2
        imem[5]=32'h0020E333; // or   x6,x1,x2  ->14
        imem[6]=32'h0030C393; // xori x7,x1,3   ->5
        imem[7]=32'h0020A433; // slt  x8,x1,x2  ->1
    end
    assign imem_rdata = imem[imem_addr[31:2]];
    assign dmem_rdata = 32'd0;

    initial begin
        $dumpfile("wave.vcd");
        $dumpvars(0, tb_rv);
        reset = 1; @(posedge clk); #1; reset = 0;

        repeat (9) begin
            @(posedge clk); #1;
            $display("pc=%0d | x1=%0d x2=%0d x3=%0d x4=%0d x5=%0d x6=%0d x7=%0d x8=%0d",
                pc_current-4, dut.rf.regs[1], dut.rf.regs[2], dut.rf.regs[3],
                dut.rf.regs[4], dut.rf.regs[5], dut.rf.regs[6], dut.rf.regs[7],
                dut.rf.regs[8]);
        end
        $finish;
    end
endmodule
