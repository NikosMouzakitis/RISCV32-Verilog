// tests/tb_isa.v — run one riscv-tests ISA test on the SoC and report.
//
// The test signals its result by writing to the halt/tohost MMIO address;
// soc.v latches that value in `tohost`:
//     1                  -> PASS
//     (N << 1) | 1       -> FAIL, sub-test N (the TEST_CASE number in the .S)
// Anything else (an ebreak halt, or no halt before the cycle limit) is an
// error: the core went somewhere it shouldn't have.
//
// Prints exactly one result line beginning with PASS / FAIL / TIMEOUT so the
// runner script can grep it.
//
// Plusargs:  +HEX=<file>       program image (required)
//            +NAME=<string>    label for the result line
//            +VCD=<file>       dump waveforms (off unless given)
//            +MAXCYC=<n>       cycle limit (default 100000)
`timescale 1ns/1ps
module tb_isa;
    reg clk = 0, reset = 1;
    always #5 clk = ~clk;

    wire halted, io_valid;
    wire [7:0] io_char;
    soc dut(.clk(clk), .reset(reset), .halted(halted),
            .io_valid(io_valid), .io_char(io_char));

    reg [1023:0] hexfile, vcdfile, name;
    integer i, cyc, maxcyc;
    reg [31:0] code;

    initial begin
        if (!$value$plusargs("HEX=%s", hexfile)) begin
            $display("TIMEOUT ?  (no +HEX given)"); $finish;
        end
        if (!$value$plusargs("NAME=%s", name))   name   = hexfile;
        if (!$value$plusargs("MAXCYC=%d", maxcyc)) maxcyc = 100000;
        if ($value$plusargs("VCD=%s", vcdfile)) begin
            $dumpfile(vcdfile); $dumpvars(0, tb_isa);
        end

        for (i = 0; i < 16384; i = i + 1) dut.ram[i] = 32'h00000013;  // nop
        $readmemh(hexfile, dut.ram);

        repeat (2) @(posedge clk); #1 reset = 0;
        cyc = 0;
        while (!halted && cyc < maxcyc) begin @(posedge clk); cyc = cyc + 1; end
        #1;
        code = dut.tohost;

        if (!halted)
            $display("TIMEOUT %0s  (%0d cycles, pc=0x%08h)", name, cyc, dut.pc_current);
        else if (code == 32'd1)
            $display("PASS    %0s  (%0d cycles)", name, cyc);
        else if (code[0])
            $display("FAIL    %0s  sub-test %0d  (%0d cycles)", name, code >> 1, cyc);
        else
            $display("FAIL    %0s  halted without a result (tohost=0x%08h, pc=0x%08h)",
                     name, code, dut.pc_current);
        $finish;
    end
endmodule
