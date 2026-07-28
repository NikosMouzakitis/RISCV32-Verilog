// tb_regfile.v — standalone test for the register file.
`timescale 1ns/1ps

module tb_regfile;
    reg         clk;
    reg         we;
    reg  [4:0]  rs1, rs2, rd;
    reg  [31:0] wdata;
    wire [31:0] rdata1, rdata2;

    regfile dut(
        .clk(clk), .we(we),
        .rs1(rs1), .rs2(rs2), .rd(rd),
        .wdata(wdata), .rdata1(rdata1), .rdata2(rdata2)
    );

    initial clk = 0;
    always #5 clk = ~clk;

    // Task: write `val` to register `addr` on one clock edge
    task write_reg(input [4:0] addr, input [31:0] val);
        begin
            @(negedge clk);
            rd = addr; wdata = val; we = 1;
            @(posedge clk); #1;
            we = 0;
        end
    endtask

    initial begin
        $dumpfile("wave_regfile.vcd");
        $dumpvars(0, tb_regfile);
        we = 0; rs1 = 0; rs2 = 0; rd = 0; wdata = 0;

        // Write 5 -> x1, 7 -> x2, 99 -> x5
        write_reg(5'd1, 32'd5);
        write_reg(5'd2, 32'd7);
        write_reg(5'd5, 32'd99);

        // Read them back
        rs1 = 5'd1; rs2 = 5'd2; #1;
        $display("x1=%0d (want 5)   x2=%0d (want 7)", rdata1, rdata2);
        rs1 = 5'd5; rs2 = 5'd0; #1;
        $display("x5=%0d (want 99)  x0=%0d (want 0)", rdata1, rdata2);

        // Try to write x0 — must stay 0
        write_reg(5'd0, 32'hDEADBEEF);
        rs1 = 5'd0; #1;
        $display("x0 after write=%0d (want 0)  <-- x0 guard test", rdata1);

        $finish;
    end
endmodule
