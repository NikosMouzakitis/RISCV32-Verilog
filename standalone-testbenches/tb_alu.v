// tb_alu.v — standalone ALU test. Pure combinational, no clock needed.
`timescale 1ns/1ps

module tb_alu;
    reg  [31:0] a, b;
    reg  [3:0]  op;
    wire [31:0] result;
    wire        zero;

    alu dut(.a(a), .b(b), .alu_op(op), .result(result), .zero(zero));

    integer errors = 0;

    task check(input [31:0] got, input [31:0] want, input [127:0] name);
        begin
            if (got !== want) begin
                $display("FAIL %0s: got %0d, want %0d", name, $signed(got), $signed(want));
                errors = errors + 1;
            end else
                $display("ok   %0s = %0d", name, $signed(got));
        end
    endtask

    initial begin
        a = 32'd12; b = 32'd5;  op = 4'b0000; #1 check(result, 32'd17, "ADD");
        a = 32'd12; b = 32'd5;  op = 4'b0001; #1 check(result, 32'd7,  "SUB");
        a = 32'hF0; b = 32'h0F; op = 4'b0010; #1 check(result, 32'h00, "AND");
        a = 32'hF0; b = 32'h0F; op = 4'b0011; #1 check(result, 32'hFF, "OR");
        a = 32'hFF; b = 32'h0F; op = 4'b0100; #1 check(result, 32'hF0, "XOR");
        a = 32'd1;  b = 32'd4;  op = 4'b0101; #1 check(result, 32'd16, "SLL");
        a = 32'd64; b = 32'd2;  op = 4'b0110; #1 check(result, 32'd16, "SRL");
        a = -32'd8; b = 32'd1;  op = 4'b0111; #1 check(result, -32'd4, "SRA");
        a = -32'd3; b = 32'd2;  op = 4'b1000; #1 check(result, 32'd1,  "SLT signed(-3<2)");
        a = -32'd3; b = 32'd2;  op = 4'b1001; #1 check(result, 32'd0,  "SLTU(big<2)");

        // zero flag
        a = 32'd5; b = 32'd5; op = 4'b0001; #1
        if (zero !== 1'b1) begin $display("FAIL zero flag"); errors=errors+1; end
        else $display("ok   zero flag on 5-5");

        if (errors == 0) $display("\nALL ALU TESTS PASSED");
        else             $display("\n%0d FAILURE(S)", errors);
        $finish;
    end
endmodule
