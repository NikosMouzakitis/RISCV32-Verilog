// tb_custom.v — run custom-asm/prog.s on riscv_core alone (no SoC).
// Generic: no expected values, just a cycle trace and a final dump of
// all registers and the non-zero data-memory words.
//
// Plusargs:  +HEX=<file>  (default custom-asm/prog.hex)
//            +VCD=<file>  (default custom-asm/prog.vcd)
`timescale 1ns/1ps
module tb_custom;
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

    reg [31:0] imem [0:255];
    assign imem_rdata = imem[imem_addr[9:2]];

    reg [1023:0] hexfile, vcdfile;
    integer k, cyc;

    initial begin
        if (!$value$plusargs("HEX=%s", hexfile)) hexfile = "custom-asm/prog.hex";
        if (!$value$plusargs("VCD=%s", vcdfile)) vcdfile = "custom-asm/prog.vcd";
        for (k = 0; k < 256; k = k + 1) imem[k] = 32'h00000013;
        $readmemh(hexfile, imem);

        $dumpfile(vcdfile);
        $dumpvars(0, tb_custom);
        for (k = 0; k < 32; k = k + 1) $dumpvars(0, dut.rf.regs[k]);

        @(posedge clk); #1 reset = 0;
        cyc = 0;
        while (!halted && cyc < 10000) begin
            @(posedge clk); #1;
            $display("cyc=%0d pc=0x%08h instr=0x%08h stall=%b",
                     cyc, pc_current, imem_rdata, dut.stall);
            cyc = cyc + 1;
        end
        // snapshot NOW: EBREAK traps to mtvec (0) and the core keeps running,
        // so any extra cycle would start re-executing the program.
        $display("\n--- %0d cycles, halted=%b ---", cyc, halted);
        if (!halted) $display("WARNING: cycle limit hit before EBREAK");
        $display("\nregisters:");
        for (k = 0; k < 32; k = k + 1)
            $display("  x%-2d = 0x%08h  (%0d)", k,
                     dut.rf.regs[k], $signed(dut.rf.regs[k]));
        $display("\ndata memory (written, non-zero words):");
        for (k = 0; k < 256; k = k + 1)
            if (^dm.mem[k] !== 1'bx && dm.mem[k] != 32'h0)
                $display("  [0x%03h] = 0x%08h  (%0d)", k*4, dm.mem[k], $signed(dm.mem[k]));
        repeat (2) @(posedge clk);   // a little tail in the waveform
        $finish;
    end
endmodule
