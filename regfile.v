// regfile.v — RV32I register file.
// 32 registers, each 32 bits. Two read ports, one write port.
// x0 is hardwired to zero: writes to it are ignored, reads return 0.

module regfile(
    input             clk,
    input             we,        // write enable
    input      [4:0]  rs1,       // read address 1
    input      [4:0]  rs2,       // read address 2
    input      [4:0]  rd,        // write address
    input      [31:0] wdata,     // data to write
    output     [31:0] rdata1,    // read data 1
    output     [31:0] rdata2     // read data 2
);

    // 32 storage registers
    reg [31:0] regs [0:31];

    // --- Write port (synchronous) ---
    // Write on the clock edge, but never to x0 (the x0 guard).
    always @(posedge clk) begin
        if (we && (rd != 5'd0))
            regs[rd] <= wdata;
    end

    // --- Read ports (combinational) ---
    // Reading x0 always yields 0, regardless of what's in regs[0].
    assign rdata1 = (rs1 == 5'd0) ? 32'd0 : regs[rs1];
    assign rdata2 = (rs2 == 5'd0) ? 32'd0 : regs[rs2];

endmodule
