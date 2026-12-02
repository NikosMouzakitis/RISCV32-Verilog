// tb_core_asm.v — run an assembled program on riscv_core alone (no SoC).
//
// The core gets a behavioural instruction ROM (loaded with $readmemh) and a
// dmem instance. The program ends with EBREAK, which raises `halted`.
//
// Plusargs:
//   +HEX=<file>   instruction image   (default asm/mul_test.hex)
//   +VCD=<file>   waveform output     (default asm/mul_test.vcd)
`timescale 1ns/1ps
module tb_core_asm;
    reg clk = 0, reset = 1;
    always #5 clk = ~clk;

    wire [31:0] imem_addr, imem_rdata;
    wire        dmem_we;
    wire [31:0] dmem_addr, dmem_wdata, dmem_rdata, pc_current;
    wire [3:0]  dmem_be;
    wire        halted;

    riscv_core dut(.clk(clk), .reset(reset),
        .imem_addr(imem_addr), .imem_rdata(imem_rdata),
        .dmem_we(dmem_we), .dmem_addr(dmem_addr), .dmem_wdata(dmem_wdata),
        .dmem_be(dmem_be), .dmem_rdata(dmem_rdata),
        .pc_current(pc_current), .halted(halted));

    dmem #(.WORDS(256)) dm(.clk(clk), .we(dmem_we), .addr(dmem_addr),
        .wdata(dmem_wdata), .be(dmem_be), .rdata(dmem_rdata));

    // instruction ROM, pre-filled with NOPs
    reg [31:0] imem [0:255];
    assign imem_rdata = imem[imem_addr[9:2]];

    reg [1023:0] hexfile, vcdfile;
    integer k, cyc, errors;

    task check(input [8*12-1:0] name, input [31:0] got, input [31:0] exp);
        begin
            if (got === exp) $display("  PASS %0s = 0x%08h", name, got);
            else begin
                $display("  FAIL %0s = 0x%08h (expected 0x%08h)", name, got, exp);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        if (!$value$plusargs("HEX=%s", hexfile)) hexfile = "asm/mul_test.hex";
        if (!$value$plusargs("VCD=%s", vcdfile)) vcdfile = "asm/mul_test.vcd";
        for (k = 0; k < 256; k = k + 1) imem[k] = 32'h00000013;
        $readmemh(hexfile, imem);

        $dumpfile(vcdfile);
        $dumpvars(0, tb_core_asm);
        // Icarus skips memory arrays by default: dump the register file explicitly
        for (k = 0; k < 32; k = k + 1) $dumpvars(0, dut.rf.regs[k]);

        @(posedge clk); #1 reset = 0;
        cyc = 0;
        while (!halted && cyc < 1000) begin
            @(posedge clk); #1;
            $display("cyc=%0d pc=0x%08h instr=0x%08h stall=%b",
                     cyc, pc_current, imem_rdata, dut.stall);
            cyc = cyc + 1;
        end
        repeat (2) @(posedge clk);   // a little tail in the waveform

        $display("\n--- results (%0d cycles, halted=%b) ---", cyc, halted);
        errors = 0;
        check("a2 mul",    dut.rf.regs[12], 32'hffffea61);
        check("a3 mulh",   dut.rf.regs[13], 32'hffffffff);
        check("a6 mul",    dut.rf.regs[16], 32'h242d2080);
        check("a7 mulh",   dut.rf.regs[17], 32'hf8cc93d6);
        check("t3 mulhu",  dut.rf.regs[28], 32'h0b00ea4e);
        check("t4 mulhsu", dut.rf.regs[29], 32'h0b00ea4e);
        check("dmem[0]",   dm.mem[0],       32'hffffea61);
        check("dmem[1]",   dm.mem[1],       32'h242d2080);
        check("dmem[2]",   dm.mem[2],       32'hf8cc93d6);
        if (errors) $display("\n*** %0d FAILURE(S) ***", errors);
        else        $display("\nALL PASS");
        $finish;
    end
endmodule
