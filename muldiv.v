// muldiv.v — multi-cycle multiply/divide unit for the RV32 M extension.
// Uses a start/busy/done handshake so the core can STALL while it works.
//
// Iterative algorithms (one bit per cycle => ~32 cycles) so the stall is real
// and observable, and so it maps to reasonable hardware (no huge combinational
// divider). Multiply: shift-and-add. Divide: restoring division.
//
// Operation select (op), matching M-extension funct3:
//   000 MUL     001 MULH    010 MULHSU  011 MULHU
//   100 DIV     101 DIVU    110 REM     111 REMU

module muldiv(
    input             clk,
    input             reset,
    input             start,       // pulse high for 1 cycle to begin
    input      [2:0]  op,          // which M operation (funct3)
    input      [31:0] a,           // rs1
    input      [31:0] b,           // rs2
    output reg [31:0] result,
    output reg        busy,        // high while computing
    output reg        done         // 1-cycle pulse when result is ready
);
    // decode op
    wire is_mul  = (op == 3'b000);
    wire is_mulh = (op == 3'b001);
    wire is_mulhsu=(op == 3'b010);
    wire is_mulhu= (op == 3'b011);
    wire is_div  = (op == 3'b100);
    wire is_divu = (op == 3'b101);
    wire is_rem  = (op == 3'b110);
    wire is_remu = (op == 3'b111);

    wire is_any_mul = is_mul | is_mulh | is_mulhsu | is_mulhu;
    wire is_any_div = is_div | is_divu | is_rem | is_remu;

    // ---- state machine ----
    localparam IDLE=2'd0, RUN=2'd1, FIN=2'd2;
    reg [1:0]  state;
    reg [5:0]  count;         // iteration counter (0..32)

    // ---- multiply working registers ----
    // 64-bit accumulator; we handle sign by operating on magnitudes.
    reg [63:0] mul_acc;
    reg [63:0] multiplicand; // shifted left each step
    reg [31:0] multiplier;   // shifted right each step
    reg        mul_neg;      // final sign for signed products

    // ---- divide working registers ----
    reg [31:0] quotient;
    reg [31:0] remainder;
    reg [31:0] divisor;
    reg [31:0] dividend;
    reg        div_neg_q, div_neg_r;

    // sign helpers
    wire signa = a[31];
    wire signb = b[31];
    wire [31:0] abs_a = signa ? (~a + 1) : a;
    wire [31:0] abs_b = signb ? (~b + 1) : b;

    always @(posedge clk) begin
        if (reset) begin
            state<=IDLE; busy<=0; done<=0; result<=0; count<=0;
        end else begin
            done <= 0;  // default: done is a 1-cycle pulse
            case (state)
                // -------- IDLE: wait for start --------
                IDLE: begin
                    if (start) begin
                        busy  <= 1;
                        count <= 0;
                        if (is_any_mul) begin
                            // choose operand signedness per op
                            // MUL/MULH: both signed; MULHU: both unsigned;
                            // MULHSU: a signed, b unsigned
                            multiplicand <= {32'b0,
                                (is_mulh|is_mul|is_mulhsu) ? abs_a : a};
                            multiplier   <= (is_mulh|is_mul) ? abs_b : b;
                            mul_acc  <= 0;
                            // sign of result: for signed forms, XOR of operand signs
                            mul_neg  <= (is_mul|is_mulh) ? (signa ^ signb) :
                                        (is_mulhsu)      ? signa : 1'b0;
                            state <= RUN;
                        end else begin
                            // divide setup (operate on magnitudes for signed)
                            dividend  <= (is_div|is_rem) ? abs_a : a;
                            divisor   <= (is_div|is_rem) ? abs_b : b;
                            quotient  <= 0;
                            remainder <= 0;
                            // divide by zero must give all-ones (-1) for ANY
                            // dividend; the raw quotient already is all-ones,
                            // so don't let the sign fix-up negate it.
                            div_neg_q <= (is_div && b != 0) ? (signa ^ signb) : 1'b0;
                            div_neg_r <= (is_rem) ? signa : 1'b0;
                            state <= RUN;
                        end
                    end
		end

                // -------- RUN: iterate 32 steps --------
                RUN: begin
                    if (is_any_mul) begin
                        // shift-and-add: if low bit of multiplier set, add multiplicand
                        if (multiplier[0]) mul_acc <= mul_acc + multiplicand;
                        multiplicand <= multiplicand << 1;
                        multiplier   <= multiplier   >> 1;
                    end else begin
                        // restoring division, MSB-first
                        // shift remainder left, bring in next dividend bit
                        // (we process dividend from bit 31 down)
                        // rem_shift = {remainder[30:0], dividend[31]}
                        reg [31:0] rem_shift;
                        rem_shift = {remainder[30:0], dividend[31]};
                        dividend <= dividend << 1;
                        if (rem_shift >= divisor) begin
                            remainder <= rem_shift - divisor;
                            quotient  <= {quotient[30:0], 1'b1};
                        end else begin
                            remainder <= rem_shift;
                            quotient  <= {quotient[30:0], 1'b0};
                        end
                    end

                    count <= count + 1;
                    if (count == 6'd31) state <= FIN;
                end

                // -------- FIN: apply signs, present result --------
                FIN: begin
                    busy <= 0;
                    done <= 1;
                    if (is_any_mul) begin
                        // pick low or high 32 bits
                        reg [63:0] prod;
                        prod = mul_neg ? (~mul_acc + 1) : mul_acc;
                        result <= is_mul ? prod[31:0] : prod[63:32];
                    end else begin
                        if (is_div | is_divu)
                            result <= div_neg_q ? (~quotient + 1) : quotient;
                        else
                            result <= div_neg_r ? (~remainder + 1) : remainder;
                    end
                    state <= IDLE;
                end
		default: state <= IDLE;
            endcase

        end
    end
endmodule
