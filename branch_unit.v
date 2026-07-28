// branch_unit.v — evaluates the branch condition for B-type instructions.
// Given rs1, rs2, and funct3, decides whether the branch is taken.
// funct3 encodings (RISC-V spec):
//   000 beq  (==)     001 bne  (!=)
//   100 blt  (<  signed)   101 bge  (>= signed)
//   110 bltu (<  unsigned) 111 bgeu (>= unsigned)

module branch_unit(
    input      [2:0]  funct3,
    input      [31:0] rs1,
    input      [31:0] rs2,
    output reg        take       // 1 => branch is taken
);
    wire eq  = (rs1 == rs2);
    wire lt  = ($signed(rs1) < $signed(rs2)); // signed less-than
    wire ltu = (rs1 < rs2);                    // unsigned less-than

    always @(*) begin
        case (funct3)
            3'b000: take =  eq;    // beq
            3'b001: take = ~eq;    // bne
            3'b100: take =  lt;    // blt
            3'b101: take = ~lt;    // bge
            3'b110: take =  ltu;   // bltu
            3'b111: take = ~ltu;   // bgeu
            default: take = 1'b0;
        endcase
    end
endmodule
