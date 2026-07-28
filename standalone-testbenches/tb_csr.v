`timescale 1ns/1ps
module tb_csr;
    reg clk,reset,csr_en,trap,mret;
    reg [11:0] csr_addr; reg [1:0] csr_cmd;
    reg [31:0] csr_wval,trap_cause,trap_pc,trap_val;
    wire [31:0] csr_rdata,mtvec_out,mepc_out;
    integer errors=0;

    csr dut(.clk(clk),.reset(reset),.csr_en(csr_en),.csr_addr(csr_addr),
        .csr_cmd(csr_cmd),.csr_wval(csr_wval),.csr_rdata(csr_rdata),
        .trap(trap),.trap_cause(trap_cause),.trap_pc(trap_pc),.trap_val(trap_val),
        .mret(mret),.mtvec_out(mtvec_out),.mepc_out(mepc_out));

    initial clk=0; always #5 clk=~clk;

    task wcsr(input [11:0] a, input [1:0] cmd, input [31:0] v);
        begin @(negedge clk); csr_en=1; csr_addr=a; csr_cmd=cmd; csr_wval=v;
              @(posedge clk); #1; csr_en=0; end
    endtask
    task chk(input [31:0] got,input [31:0] want,input [63:0] nm);
        begin if(got!==want) begin $display("FAIL %0s got 0x%08h want 0x%08h",nm,got,want); errors=errors+1; end
              else $display("ok   %0s = 0x%08h",nm,got); end
    endtask

    initial begin
        reset=1; csr_en=0; trap=0; mret=0; csr_cmd=0; csr_wval=0;
        trap_cause=0; trap_pc=0; trap_val=0; csr_addr=0;
        @(posedge clk); #1; reset=0;

        // write mtvec = 0x100 via csrrw
        wcsr(12'h305, 2'b01, 32'h100);
        chk(mtvec_out, 32'h100, "mtvec after write");

        // csrrs to set bits in mscratch
        wcsr(12'h340, 2'b01, 32'hF0);   // mscratch = 0xF0
        wcsr(12'h340, 2'b10, 32'h0F);   // set 0x0F -> 0xFF
        csr_addr=12'h340; #1 chk(csr_rdata, 32'hFF, "mscratch after set");

        // csrrc to clear bits
        wcsr(12'h340, 2'b11, 32'h0F);   // clear 0x0F -> 0xF0
        csr_addr=12'h340; #1 chk(csr_rdata, 32'hF0, "mscratch after clear");

        // simulate a trap: pc=0x44, cause=11 (ecall)
        @(negedge clk); trap=1; trap_pc=32'h44; trap_cause=32'd11; trap_val=0;
        @(posedge clk); #1; trap=0;
        chk(mepc_out, 32'h44, "mepc after trap");
        csr_addr=12'h342; #1 chk(csr_rdata, 32'd11, "mcause after trap");

        // mret should restore; mepc stays for the PC redirect
        @(negedge clk); mret=1; @(posedge clk); #1; mret=0;
        chk(mepc_out, 32'h44, "mepc still valid for return");

        if(errors==0) $display("\nCSR OK"); else $display("\n%0d FAIL",errors);
        $finish;
    end
endmodule
