`timescale 1ns/1ps
module tb_imm_gen;
    reg  [31:0] instr;
    wire [31:0] imm;
    integer errors = 0;
    imm_gen dut(.instr(instr), .imm(imm));

    task check(input [31:0] got, input signed [31:0] want, input [63:0] name);
        begin
            if ($signed(got) !== want) begin
                $display("FAIL %0s: got %0d want %0d", name, $signed(got), want);
                errors=errors+1;
            end else $display("ok   %0s imm=%0d", name, $signed(got));
        end
    endtask

    initial begin
        instr = 32'h00552A23; #1 check(imm, 20,  "sw+20");
        instr = 32'hFE552E23; #1 check(imm, -4,  "sw-4");
        instr = 32'h00812083; #1 check(imm, 8,   "lw+8");
        if (errors==0) $display("\nIMM_GEN OK"); else $display("\n%0d FAIL",errors);
        $finish;
    end
endmodule
