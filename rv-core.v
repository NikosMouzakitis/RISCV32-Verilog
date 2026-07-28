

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


	localparam OP     = 7'b0110011; // R-type
	localparam OP_IMM = 7'b0010011; // I-type ALU
	localparam LOAD   = 7'b0000011;
	localparam STORE  = 7'b0100011;
	wire is_rtype  = (opcode == OP);
	wire is_op_imm = (opcode == OP_IMM);
	wire is_load   = (opcode == LOAD);
	wire is_store  = (opcode == STORE);
 

	//IMMEDIATE
	wire [31:0] imm;
	imm_gen ig(
		.instr(instr), 
		.imm(imm)
	);

	// main control here
	// alu_src 0 second ALU operand is a register, if 1 = immediate type
	
	wire alu_src = is_op_imm | is_load | is_store;
	wire [1:0] alu_ctl = is_rtype ? 2'b10 :
                         (is_load | is_store) ? 2'b00 : 2'b11;
	wire mem_read  = is_load;
	wire mem_write = is_store;
	// Write back to register: R-type, I-type ALU, and loads (not stores)
	wire reg_we    = is_rtype | is_op_imm | is_load;
	// Writeback source: 1 = loaded data, 0 = ALU result
	wire mem_to_reg = is_load;

	// ---------------- REGISTER FILE ----------------
	wire [31:0] reg_rdata1, reg_rdata2;
	wire [31:0] wb_data; //write-back
	 
	regfile rf(
		.clk(clk),
		.we(reg_we),
		.rs1(rs1), .rs2(rs2), .rd(rd),
		.wdata(wb_data),
		.rdata1(reg_rdata1),
		.rdata2(reg_rdata2)
	);
	
	//ALU and control
	wire [3:0] alu_op;
	alu_control actl(
		.alu_ctl(alu_ctl),
		.funct3(funct3),
		.funct7(funct7),
		.alu_op(alu_op)
	);
	//multiplexing immidiate or data from register 2.	
	wire [31:0] alu_b = alu_src ? imm : reg_rdata2;
	wire [31:0] alu_result; 
	wire alu_zero;
	alu a0(
		.a(reg_rdata1),
		.b(alu_b),
		.alu_op(alu_op),
		.result(alu_result),
		.zero(alu_zero)
	);
	
	// LOAD AND STORE UNIT
	wire [31:0] load_result;
	lsu ls(
		.funct3(funct3),
		.addr(alu_result),
		.store_data(reg_rdata2),
		.mem_read(mem_read),
		.mem_write(mem_write),
		.mem_rdata(dmem_rdata),
		.be(dmem_be),
		.mem_wdata(dmem_wdata),
		.load_result(load_result)
	);
	assign dmem_addr = alu_result;
	assign dmem_we = mem_write;

	// ---------------- WRITEBACK ----------------
	assign wb_data = mem_to_reg? load_result: alu_result;

//	assign dmem_we = 1'b0;
//	assign dmem_addr = 32'd0;
//	assign dmem_waddr = 32'd0;
//	assign dmem_be = 4'd0;
	assign halted = 1'b0;
endmodule
