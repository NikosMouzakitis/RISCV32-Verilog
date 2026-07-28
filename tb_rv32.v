// tb_rv.v — Step 5 harness: store then load, with a real dmem instance.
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

    // Real data memory, connected to the core's dmem_* ports
    dmem #(.WORDS(256)) dm(
        .clk(clk), .we(dmem_we), .addr(dmem_addr),
        .wdata(dmem_wdata), .be(dmem_be), .rdata(dmem_rdata)
    );

    initial clk = 0;
    always #5 clk = ~clk;

    // Instruction memory
    reg [31:0] imem [0:255];
    integer k;
    initial begin
        for (k=0;k<256;k=k+1) imem[k]=32'h00000013;
        imem[0]=32'h02A00093; imem[1]=32'h06400113; imem[2]=32'h00112023;
        imem[3]=32'h00012183; imem[4]=32'h00700213; imem[5]=32'h00412223;
        imem[6]=32'h00412283; imem[7]=32'h00110423; imem[8]=32'h00814303;
    end
    assign imem_rdata = imem[imem_addr[31:2]];

    initial begin
        $dumpfile("wave.vcd");
        $dumpvars(0, tb_rv);
        reset=1; @(posedge clk); #1; reset=0;
        repeat (10) begin
            @(posedge clk); #1;
            $display("pc=%0d | x1=%0d x2=%0d x3=%0d x5=%0d x6=%0d | mem[100]=%0d mem[104]=%0d",
                pc_current-4, dut.rf.regs[1], dut.rf.regs[2], dut.rf.regs[3],
                dut.rf.regs[5], dut.rf.regs[6], dm.mem[25], dm.mem[26]);
        end
        $finish;
    end
endmodule
