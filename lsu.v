// lsu.v 
// Load/Store Unit.
// Bridge between the core and data memory. 
// Handles access size (byte/half/word),
// byte-enable generation for stores, 
// and sign/zero extension for loads.
//
// funct3 encodes size+signedness per the RISC-V spec:
//   000 lb  (signed byte)     100 lbu (unsigned byte)
//   001 lh  (signed half)     101 lhu (unsigned half)
//   010 lw  (word)
// Stores use funct3: 000 sb, 001 sh, 010 sw.

module lsu(
    input      [2:0]  funct3,
    input      [31:0] addr,        // effective byte address (from ALU)
    input      [31:0] store_data,  // value from rs2 (for stores)
    input             mem_read,
    input             mem_write,
    input      [31:0] mem_rdata,   // raw word from data memory
    output     [3:0]  be,          // byte enables to memory
    output reg [31:0] mem_wdata,   // aligned write data to memory
    output reg [31:0] load_result  // extended value for writeback
);
    wire [1:0] off = addr[1:0];    // byte offset within the word

    // ---- Byte enables for stores ----
    reg [3:0] be_r;
    always @(*) begin
        be_r = 4'b0000;
        if (mem_write) begin
            case (funct3)
                3'b000: be_r = 4'b0001 << off;         // sb: one byte
                3'b001: be_r = 4'b0011 << off;         // sh: two bytes
                3'b010: be_r = 4'b1111;                // sw: full word
                default: be_r = 4'b0000;
            endcase
        end
    end
    assign be = be_r;

    // ---- Align store data into the right byte lane ----
    always @(*) begin
        case (funct3)
            3'b000: mem_wdata = store_data[7:0]  << (8*off);   // sb
            3'b001: mem_wdata = store_data[15:0] << (8*off);   // sh
            default: mem_wdata = store_data;                    // sw
        endcase
    end

    // ---- Load: select the addressed bytes and extend ----
    wire [7:0]  byte_sel = mem_rdata[8*off +: 8];
    wire [15:0] half_sel = mem_rdata[16*addr[1] +: 16];
    always @(*) begin
        case (funct3)
            3'b000: load_result = {{24{byte_sel[7]}},  byte_sel};   // lb  signed
            3'b100: load_result = {24'b0,              byte_sel};   // lbu
            3'b001: load_result = {{16{half_sel[15]}}, half_sel};   // lh  signed
            3'b101: load_result = {16'b0,              half_sel};   // lhu
            default: load_result = mem_rdata;                        // lw
        endcase
    end
endmodule
