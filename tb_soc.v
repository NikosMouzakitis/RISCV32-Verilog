// tb_soc.v — run a real compiled C program, print its output, stop on halt.
`timescale 1ns/1ps
module tb_soc;
    reg clk, reset;
    wire halted;
    wire io_valid; wire [7:0] io_char;

    soc dut(.clk(clk), .reset(reset), .halted(halted),
            .io_valid(io_valid), .io_char(io_char));

    initial clk = 0; always #5 clk = ~clk;

    // Load the compiled program into RAM before running
    integer i;
    initial begin
        for (i=0;i<16384;i=i+1) dut.ram[i]=32'h00000013; // fill with nop
        $readmemh("prog.hex", dut.ram);
    end

    // Print characters the program writes to the output MMIO
    always @(posedge clk) begin
        if (io_valid) $write("%c", io_char);
    end

    integer cyc;
    initial begin
        $dumpfile("wave_soc.vcd"); $dumpvars(0, tb_soc);
        reset=1; @(posedge clk); @(posedge clk); #1; reset=0;
        cyc=0;
        while (!halted && cyc<100000) begin @(posedge clk); cyc=cyc+1; end
        $display("\n[halted after %0d cycles]", cyc);
        $finish;
    end
endmodule
