// imm_gen.v 
// RISC-V immediate generator.
// It assembles and sign-extends the correct immediate based on instruction type.
// Different instruction formats pack the immediate into different bit
// positions; this module produces the right 32-bit value for each.

module imm_gen(
    input      [31:0] instr,
    output reg [31:0] imm
);
    wire [6:0] opcode = instr[6:0];

    // Opcodes that tell us the instruction format
    localparam OP_IMM  = 7'b0010011; // I-type ALU  (addi, ...)
    localparam LOAD    = 7'b0000011; // I-type      (lw, lb, ...)
    localparam JALR    = 7'b1100111; // I-type
    localparam STORE   = 7'b0100011; // S-type      (sw, sb, ...)
    localparam BRANCH  = 7'b1100011; // B-type      (beq, ...)
    localparam LUI     = 7'b0110111; // U-type
    localparam AUIPC   = 7'b0010111; // U-type
    localparam JAL     = 7'b1101111; // J-type

    always @(*) begin
        case (opcode)
            // I-type: imm = instr[31:20], sign-extended
            OP_IMM, LOAD, JALR:
                imm = {{20{instr[31]}}, instr[31:20]};

            // S-type: imm = instr[31:25] (high) ++ instr[11:7] (low)
            STORE:
                imm = {{20{instr[31]}}, instr[31:25], instr[11:7]};

            // B-type: imm[12|10:5|4:1|11], bit 0 is always 0 (2-byte aligned)
            BRANCH:
                imm = {{19{instr[31]}}, instr[31], instr[7],
                       instr[30:25], instr[11:8], 1'b0};

            // U-type: imm = instr[31:12] << 12, low 12 bits are 0
            LUI, AUIPC:
                imm = {instr[31:12], 12'b0};

            // J-type: imm[20|10:1|11|19:12], bit 0 always 0
            JAL:
                imm = {{11{instr[31]}}, instr[31], instr[19:12],
                       instr[20], instr[30:21], 1'b0};

            default:
                imm = 32'd0;
        endcase
    end
endmodule
