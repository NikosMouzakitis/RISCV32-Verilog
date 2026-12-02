// soc.v — ties the core to a unified memory + memory-mapped I/O.
// Memory map:
//   0x00000000 .. RAM_BYTES-1   : RAM (code, data, stack)
//   0x10000000                  : write a byte here -> print char (tohost-style)
//   0x10000004                  : write here -> halt simulation (value kept in `tohost`)
//
// Instruction fetch and data access both hit the same RAM array, so code and
// data share one address space (what compiled programs expect).

module soc #(
    parameter RAM_WORDS = 16384   // 64 KB
)(
    input         clk,
    input         reset,
    output        halted,
    // I/O side-channel for the testbench to observe
    output reg        io_valid,   // pulses when a char is written to output
    output reg [7:0]  io_char
);
    // ---- core <-> memory wires ----
    wire [31:0] imem_addr, imem_rdata;
    wire        dmem_we;
    wire [31:0] dmem_addr, dmem_wdata;
    wire [3:0]  dmem_be;
    wire [31:0] dmem_rdata;
    wire [31:0] pc_current;
    wire        core_halted;

    riscv_core cpu(
        .clk(clk), .reset(reset),
        .imem_addr(imem_addr), .imem_rdata(imem_rdata),
        .dmem_we(dmem_we), .dmem_addr(dmem_addr),
        .dmem_wdata(dmem_wdata), .dmem_be(dmem_be),
        .dmem_rdata(dmem_rdata),
        .pc_current(pc_current), .halted(core_halted)
    );

    // ---- unified RAM ----
    reg [31:0] ram [0:RAM_WORDS-1];

    // Instruction fetch (combinational read from RAM)
    assign imem_rdata = ram[imem_addr[31:2] & (RAM_WORDS-1)];

    // ---- data-side address decode ----
    localparam IO_BASE  = 32'h10000000;
    wire is_io   = (dmem_addr >= IO_BASE);
    wire is_ram  = ~is_io;
    wire io_putc = dmem_we & is_io & (dmem_addr == 32'h10000000);
    wire io_halt = dmem_we & is_io & (dmem_addr == 32'h10000004);

    // Data read from RAM (I/O reads return 0 here)
    assign dmem_rdata = is_ram ? ram[dmem_addr[31:2] & (RAM_WORDS-1)] : 32'd0;

    // ---- data-side write (RAM, byte-enabled) ----
    wire [31:0] widx = dmem_addr[31:2] & (RAM_WORDS-1);
    always @(posedge clk) begin
        if (dmem_we && is_ram) begin
            if (dmem_be[0]) ram[widx][7:0]   <= dmem_wdata[7:0];
            if (dmem_be[1]) ram[widx][15:8]  <= dmem_wdata[15:8];
            if (dmem_be[2]) ram[widx][23:16] <= dmem_wdata[23:16];
            if (dmem_be[3]) ram[widx][31:24] <= dmem_wdata[31:24];
        end
    end

    // ---- memory-mapped output ----
    always @(posedge clk) begin
        if (reset) begin io_valid<=0; io_char<=0; end
        else begin
            io_valid <= io_putc;              // 1-cycle pulse on a putc write
            if (io_putc) io_char <= dmem_wdata[7:0];
        end
    end

    // ---- halt: either core ebreak, or a write to the halt address ----
    // The value written to the halt address is latched as the exit code
    // ("tohost"): riscv-tests write 1 = pass, (testnum<<1)|1 = fail.
    reg halt_r;
    reg [31:0] tohost;
    always @(posedge clk) begin
        if (reset) begin halt_r <= 1'b0; tohost <= 32'd0; end
        else if (core_halted) halt_r <= 1'b1;
        else if (io_halt) begin halt_r <= 1'b1; tohost <= dmem_wdata; end
    end
    assign halted = halt_r;
endmodule
