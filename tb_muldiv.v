`timescale 1ns/1ps
module tb_muldiv;
    reg clk,reset,start; reg [2:0] op; reg [31:0] a,b;
    wire [31:0] result; wire busy,done;
    integer errors=0;
    muldiv dut(.clk(clk),.reset(reset),.start(start),.op(op),.a(a),.b(b),
               .result(result),.busy(busy),.done(done));
    initial clk=0; always #5 clk=~clk;

    // run one operation, return cycle count, check result
    task run_op(input [2:0] o, input [31:0] x, input [31:0] y,
                input [31:0] want, input [95:0] name);
        integer cycles;
        begin
            @(negedge clk); op=o; a=x; b=y; start=1;
            @(negedge clk); start=0;
            cycles=0;
            while (!done) begin @(posedge clk); #1; cycles=cycles+1; end
            if (result !== want) begin
                $display("FAIL %0s: got %0d want %0d", name, $signed(result), $signed(want));
                errors=errors+1;
            end else
                $display("ok   %0s = %0d  (%0d cycles, busy stalled the core)",
                         name, $signed(result), cycles);
        end
    endtask

    initial begin
        $dumpfile("wave_muldiv.vcd"); $dumpvars(0,tb_muldiv);
        reset=1; start=0; op=0; a=0; b=0;
        @(posedge clk); #1; reset=0; @(posedge clk);

        run_op(3'b000, 32'd7,   32'd6,   32'd42,  "MUL 7*6");
        run_op(3'b000, -32'd7,  32'd6,   -32'd42, "MUL -7*6");
        run_op(3'b100, 32'd100, 32'd7,   32'd14,  "DIV 100/7");
        run_op(3'b110, 32'd100, 32'd7,   32'd2,   "REM 100%7");
        run_op(3'b100, -32'd100,32'd7,   -32'd14, "DIV -100/7");
        run_op(3'b110, -32'd100,32'd7,   -32'd2,  "REM -100%7");
        run_op(3'b101, 32'd100, 32'd7,   32'd14,  "DIVU 100/7");
        run_op(3'b001, 32'd65536,32'd65536,32'd1, "MULH 65536*65536>>32");

        if(errors==0) $display("\nMULDIV OK"); else $display("\n%0d FAIL",errors);
        $finish;
    end
endmodule
