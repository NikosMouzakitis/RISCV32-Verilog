// agu.v — Address Generation Unit.
//
// Computes the effective address  rs1 + imm  with its own adder, so loads,
// stores and jalr no longer have to go through the ALU.
//
// Why: the ALU result is the output of a big mux that also carries slt/sltu
// (a full-width compare), the barrel shifter and the logic ops, all chosen by
// alu_op. Even for a plain add, alu_result only settles after the slowest of
// those. In the baseline, the store path was
//     rs1 -> ALU (add + slt + shift + op mux) -> addr[1:0] -> lane shift -> dmem_wdata
// and that was the core's critical path. With the AGU it becomes
//     rs1 -> adder -> addr[1:0] -> lane shift -> dmem_wdata
// The low address bits come out of a 2-bit add (carries only flow upward),
// so the store-lane select is ready very early.
//
// jalr also needs rs1 + imm (then clears bit 0), so it shares this adder; the
// core used to have a separate adder for that.

module agu(
    input  [31:0] base,    // rs1
    input  [31:0] offset,  // sign-extended immediate (I- or S-type)
    output [31:0] addr     // effective byte address
);
    assign addr = base + offset;
endmodule
