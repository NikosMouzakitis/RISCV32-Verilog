`timescale 1ns/1ps
module tb_rv;
    reg clk,reset;
    wire [31:0] imem_addr,imem_rdata;
    wire dmem_we; wire [31:0] dmem_addr,dmem_wdata; wire [3:0] dmem_be;
    wire [31:0] dmem_rdata,pc_current; wire halted;
    riscv_core dut(.clk(clk),.reset(reset),.imem_addr(imem_addr),.imem_rdata(imem_rdata),
        .dmem_we(dmem_we),.dmem_addr(dmem_addr),.dmem_wdata(dmem_wdata),.dmem_be(dmem_be),
        .dmem_rdata(dmem_rdata),.pc_current(pc_current),.halted(halted));
    dmem #(.WORDS(256)) dm(.clk(clk),.we(dmem_we),.addr(dmem_addr),
        .wdata(dmem_wdata),.be(dmem_be),.rdata(dmem_rdata));
    initial clk=0; always #5 clk=~clk;
    reg [31:0] imem [0:255]; integer k;
    initial begin
        for(k=0;k<256;k=k+1) imem[k]=32'h00000013;
        imem[0]=32'h00700093; imem[1]=32'h00600113; imem[2]=32'h022081B3;
        imem[3]=32'h06400213; imem[4]=32'h00700293; imem[5]=32'h02524333;
        imem[6]=32'h025263B3; imem[7]=32'h00100073;
    end
    assign imem_rdata = imem[imem_addr[31:2]];
    initial begin
        $dumpfile("wave.vcd"); $dumpvars(0,tb_rv);
        reset=1; @(posedge clk); #1; reset=0;
        k=0;
        while (!halted && k<200) begin
            @(posedge clk); #1;
            // print compactly: show pc and stall so the freeze is visible
            $display("cyc=%0d pc=%0d stall=%b md_busy=%b | x3=%0d x6=%0d x7=%0d",
                k, pc_current, dut.stall, dut.md_busy,
                dut.rf.regs[3], dut.rf.regs[6], dut.rf.regs[7]);
            k=k+1;
        end
        $display("\n--- FINAL ---");
        $display("x3 (7*6 mul)  = %0d (expect 42)", dut.rf.regs[3]);
        $display("x6 (100/7 div)= %0d (expect 14)", dut.rf.regs[6]);
        $display("x7 (100%%7 rem)= %0d (expect 2)",  dut.rf.regs[7]);
        $display("total cycles = %0d (single-cycle would be ~8)", k);
        $finish;
    end
endmodule
