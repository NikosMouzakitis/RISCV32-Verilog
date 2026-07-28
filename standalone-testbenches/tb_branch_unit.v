`timescale 1ns/1ps
module tb_branch_unit;
    reg  [2:0] f3; reg [31:0] a,b; wire take; integer errors=0;
    branch_unit dut(.funct3(f3), .rs1(a), .rs2(b), .take(take));
    task chk(input exp, input [63:0] name);
        begin
            if (take !== exp) begin $display("FAIL %0s: take=%b want %b",name,take,exp); errors=errors+1; end
            else $display("ok   %0s take=%b", name, take);
        end
    endtask
    initial begin
        a=5; b=5; f3=3'b000; #1 chk(1,"beq 5==5");
        a=5; b=6; f3=3'b000; #1 chk(0,"beq 5==6");
        a=5; b=6; f3=3'b001; #1 chk(1,"bne 5!=6");
        a=-1;b=1; f3=3'b100; #1 chk(1,"blt -1<1 signed");
        a=-1;b=1; f3=3'b110; #1 chk(0,"bltu (-1 huge) <1 unsigned");
        a=3; b=3; f3=3'b101; #1 chk(1,"bge 3>=3");
        a=7; b=2; f3=3'b111; #1 chk(1,"bgeu 7>=2");
        if(errors==0) $display("\nBRANCH_UNIT OK"); else $display("\n%0d FAIL",errors);
        $finish;
    end
endmodule
