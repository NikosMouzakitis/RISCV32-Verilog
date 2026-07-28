// alu.v — RV32I arithmetic/logic unit.
// Takes two 32-bit operands and a 4-bit operation select, produces a result
// and a zero flag (used later by branch instructions).

module alu(
    input      [31:0] a,          // first operand
    input      [31:0] b,          // second operand
    input      [3:0]  alu_op,     // which operation to perform
    output reg [31:0] result,     // operation result
    output            zero        // 1 when result == 0
);

    // Operation encodings (our own internal convention, NOT part of RISC-V).
    localparam ALU_ADD  = 4'b0000;
    localparam ALU_SUB  = 4'b0001;
    localparam ALU_AND  = 4'b0010;
    localparam ALU_OR   = 4'b0011;
    localparam ALU_XOR  = 4'b0100;
    localparam ALU_SLL  = 4'b0101; // shift left logical
    localparam ALU_SRL  = 4'b0110; // shift right logical
    localparam ALU_SRA  = 4'b0111; // shift right arithmetic
    localparam ALU_SLT  = 4'b1000; // set less than (signed)
    localparam ALU_SLTU = 4'b1001; // set less than (unsigned)

    // Shift amount is the low 5 bits of b (RV32 shifts by 0..31).
    wire [4:0] shamt = b[4:0];

    always @(*) begin
        case (alu_op)
            ALU_ADD : result = a + b;
            ALU_SUB : result = a - b;
            ALU_AND : result = a & b;
            ALU_OR  : result = a | b;
            ALU_XOR : result = a ^ b;
            ALU_SLL : result = a << shamt;
            ALU_SRL : result = a >> shamt;
            ALU_SRA : result = $signed(a) >>> shamt;      // arithmetic: sign-extends
            ALU_SLT : result = ($signed(a) < $signed(b)) ? 32'd1 : 32'd0;
            ALU_SLTU: result = (a < b) ? 32'd1 : 32'd0;   // unsigned compare
            default : result = 32'd0;
        endcase
    end

    assign zero = (result == 32'd0);

endmodule
