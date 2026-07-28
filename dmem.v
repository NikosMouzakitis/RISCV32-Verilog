// dmem.v — simple synchronous data memory (word-addressed internally).
// Byte-enables (be) allow writing individual bytes for sb/sh.
// Reads are combinational (available same cycle) for single-cycle simplicity.

module dmem #(
    parameter WORDS = 256
)(
    input             clk,
    input             we,          // write enable
    input      [31:0] addr,        // byte address
    input      [31:0] wdata,       // write data
    input      [3:0]  be,          // byte enables (one bit per byte)
    output     [31:0] rdata        // read data (combinational)
);
    reg [31:0] mem [0:WORDS-1];

    // Word index = byte address >> 2
    wire [31:0] widx = addr >> 2;

    // Combinational read
    assign rdata = mem[widx];

    // Synchronous byte-wise write
    always @(posedge clk) begin
        if (we) begin
            if (be[0]) mem[widx][7:0]   <= wdata[7:0];
            if (be[1]) mem[widx][15:8]  <= wdata[15:8];
            if (be[2]) mem[widx][23:16] <= wdata[23:16];
            if (be[3]) mem[widx][31:24] <= wdata[31:24];
        end
    end
endmodule
