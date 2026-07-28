//register file

module regfile(
	
	input clk,
	input we, //write enable
	input [4:0] rs1, //register source1
	input [4:0] rs2, //register source2
	input [4:0] rd, //register destination
	input [31:0] wdata, //data to write
	output [31:0] rdata1, //data from register1
	output [31:0] rdata2, //data from register2
);

	reg [31:0] regs[0:31]; //32 registers
	
	//guard against writing register0(hardcoded to 1)	
	always @(posedge clk) begin
		if(we && (rd != 5'd0) )
			regs[rd] <=wdata;
	end





