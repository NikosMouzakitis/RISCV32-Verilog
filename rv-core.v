

module riscv_core(
	input clk, //clock
	input reset, //reset the core
	output [31:0] imem_addr, //address of instruction to fetch.
	input  [31:0] imem_rdata, //fetched instruction.
	output  dmem_we, //write enable on the DATA MEMORY
	output  [31:0] dmem_addr, //address to write on the data memory.
	output  [31:0] dmem_wdata, //data we intend to write on the data memory.	
	output  [3:0] dmem_be, // bytes enabled to write in the data memory.	
	input   [31:0] dmem_rdata, // data we read from the data memory.
	output [31:0] pc_current, //program counter.	
	output   halted	//halted signal
);
	//program counter register
	reg [31:0] pc;

	always @(posedge clk) begin

		if(reset)
			pc <=32'd0; //start fetching from address 0 upon reset.
		else
			pc <= pc +32'd4;  //next instruction + 4 bytes.
	end

	//driving wires outside always requires assigns!
	assign imem_addr = pc;
	assign pc_current = pc;

	//DECODE all instruction fields
	wire [31:0] instr = imem_rdata;
	wire[6:0] opcode = instr[6:0];
	wire[4:0] rd = instr[11:7];
	wire[2:0] funct3 = instr[14:12];
	wire[4:0] rs1  = instr[19:15];
		wire[4:0] rs2  = instr[24:20];
	wire[6:0] funct7 = instr[31:25];

	//I-type instruction{sign extended)
	wire[31:0] imm_i = {{20{instr[31]}},instr[31:20]};
		

	// ---------------- REGISTER FILE ----------------
	wire is_op_imm = (opcode == 7'b0010011); // I-type instruction.

	wire [31:0] reg_rdata1, reg_rdata2;
	 
	    // Write-back control: for now, only OP-IMM writes back its ALU result.

	wire        reg_we    = is_op_imm;
	wire [31:0] wb_data;
	 
	regfile rf(
		.clk(clk),
		.we(reg_we),
		.rs1(rs1), .rs2(rs2), .rd(rd),
		.wdata(wb_data),
		.rdata1(reg_rdata1),
		.rdata2(reg_rdata2)
	);
	 
	// ---------------- EXECUTE (minimal) ----------------
	// For addi: result = rs1 + imm_i. (Only ADD for now.)
	wire [31:0] alu_result = reg_rdata1 + imm_i;
	 
	// ---------------- WRITEBACK ----------------
	assign wb_data = alu_result;
	assign dmem_we = 1'b0;
	assign dmem_addr = 32'd0;
	assign dmem_waddr = 32'd0;
	assign dmem_be = 4'd0;
	assign halted = 1'b0;
endmodule
