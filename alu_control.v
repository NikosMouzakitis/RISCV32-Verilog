// alu_control.v  
// decodes RISC-V funct fields into the ALU's operation select.
// The `alu_ctl` input is a hint from the main control unit about instruction
// class, so we know how to interpret funct3/funct7:
//   2'b00 -> force ADD  (used by loads/stores: address = base + offset)
//   2'b01 -> force SUB  (used by branches: compare via subtract)
//   2'b10 -> R-type: decode fully from funct3 + funct7
//   2'b11 -> I-type ALU (OP-IMM): decode from funct3 (funct7 mostly N/A)

module alu_control(
    input      [1:0] alu_ctl,     // instruction-class hint from main control
    input      [2:0] funct3,
    input      [6:0] funct7,
    output reg [3:0] alu_op
);
    // Matchin the encodings in alu.v
    localparam ALU_ADD=4'b0000, ALU_SUB=4'b0001, ALU_AND=4'b0010,
               ALU_OR =4'b0011, ALU_XOR=4'b0100, ALU_SLL=4'b0101,
               ALU_SRL=4'b0110, ALU_SRA=4'b0111, ALU_SLT=4'b1000,
               ALU_SLTU=4'b1001;


    // bit 30 of the instruction (funct7[5]) distinguishes ADD/SUB and SRL/SRA
    wire alt = funct7[5];

    always @(*) begin
        case (alu_ctl)
            2'b00: alu_op = ALU_ADD;   // load/store address
            2'b01: alu_op = ALU_SUB;   // branch compare
            2'b10: begin               // R-type
                case (funct3)
                    3'b000: alu_op = alt ? ALU_SUB : ALU_ADD; // sub if bit30 set
                    3'b001: alu_op = ALU_SLL;
                    3'b010: alu_op = ALU_SLT;
                    3'b011: alu_op = ALU_SLTU;
                    3'b100: alu_op = ALU_XOR;
                    3'b101: alu_op = alt ? ALU_SRA : ALU_SRL; // sra if bit30 set
                    3'b110: alu_op = ALU_OR;
                    3'b111: alu_op = ALU_AND;
                    default: alu_op = ALU_ADD;
                endcase
            end
            2'b11: begin               // I-type ALU (OP-IMM)
                case (funct3)
                    3'b000: alu_op = ALU_ADD;              // addi (never sub)
                    3'b001: alu_op = ALU_SLL;              // slli
                    3'b010: alu_op = ALU_SLT;              // slti
                    3'b011: alu_op = ALU_SLTU;             // sltiu
                    3'b100: alu_op = ALU_XOR;              // xori
                    3'b101: alu_op = alt ? ALU_SRA : ALU_SRL; // srai/srli
                    3'b110: alu_op = ALU_OR;               // ori
                    3'b111: alu_op = ALU_AND;              // andi
                    default: alu_op = ALU_ADD;
                endcase
            end
            default: alu_op = ALU_ADD;
        endcase
    end
endmodule
