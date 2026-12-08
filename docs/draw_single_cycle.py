#!/usr/bin/env python3
"""draw_single_cycle.py — complete schematic of the single-cycle core (riscv_core.v).

    python3 docs/draw_single_cycle.py      # -> docs/single_cycle_full.svg

Same style as draw_pipeline.py (helpers in schem.py): every signal of
riscv_core.v appears under its RTL name. The five faint zones (fetch,
decode, execute, memory, write back) only show where each piece of work
sits; in this core all of it happens in ONE clock cycle.
"""
from schem import *  # noqa: F403  (shared drawing helpers)

W, H = 2700, 1920
CORE = (18, 70, W - 40, 1600)
BOT = CORE[1] + CORE[3]          # 1670
Y_WB = 1600                      # wb_data feedback to the register file

svg_open(W, H, "RV32IM single-cycle core — riscv_core.v (with AGU)",
         "One instruction per clock cycle (mul/div: ~34 cycles, the core stalls).  Every signal name below "
         "is the name used in the RTL.  State (pc, registers, CSRs, data memory, halted_r, md_started) "
         "updates on the rising edge of clk.")
rect(*CORE, fill="none", stroke="#888", sw=1.5, rx=10, dash="10,6")
text(CORE[0] + CORE[2] - 12, CORE[1] + 18, "riscv_core  (riscv_core.v)", 13, anchor="end", color="#888",
     weight="bold")

# faint phase zones (all inside one cycle)
for x in (440, 960, 1700, 2120):
    add(f'<line x1="{x}" y1="90" x2="{x}" y2="{Y_WB - 30}" stroke="#d8d8d8" stroke-width="2" '
        f'stroke-dasharray="2,6"/>')
for xc, name in ((230, "fetch"), (590, "decode / register read"), (1330, "execute"),
                 (2100, "memory"), (2390, "write back")):
    rect(xc - len(name) * 5, Y_WB - 58, len(name) * 10, 24, "white", "white", 0, rx=0)
    text(xc, Y_WB - 40, name, 16, weight="bold", color="#b0b0b0")
text(1330, Y_WB - 20, "(all five phases happen in the same clock cycle)", 11, color="#b0b0b0")

# ---------------------------------------------------------------- fetch
# pc register with its hold mux (stall)
mux(90, 400, 28, 90, [(420, "next_pc"), (470, "pc (hold)")])
ctl(104, 510, "stall", size=10)
cwire([(104, 502), (104, 482)])
rect(160, 395, 56, 100, "white", BLACK, 1.8, rx=4)
text(188, 440, "pc", 15, weight="bold")
clk_mark(188, 495)
ctl(188, 512, "reset → 0", size=9)
wire([(118, 445), (160, 445)])
wire([(216, 445), (260, 445)], arrow=False)
dot(260, 445)
# hold input
wire([(260, 445), (260, 560), (70, 560), (70, 470), (90, 470)])
dot(260, 560)
# next_pc feedback along the top
Y_NPC = 102
wire([(1660, 296), (1680, 296), (1680, Y_NPC), (50, Y_NPC), (50, 420), (90, 420)], w=2)
text(900, Y_NPC - 6, "next_pc", 13, weight="bold")
# pc to the pc+4 adder and the pc+imm adder
wire([(260, 445), (260, 300), (300, 300)])
dot(260, 300)
wire([(260, 300), (260, 150), (1090, 150), (1090, 255), (1120, 255)])
text(700, 144, "pc", 11)
adder(300, 285, 40, 70)
text(286, 345, "4", 12)
wire([(292, 340), (300, 340)])
wire([(340, 320), (380, 320), (380, 200), (1600, 200)])
text(390, 194, "pc_plus4", 11, anchor="start", weight="bold")
dot(380, 200)
# memory ports
wire([(260, 560), (260, BOT)])
port(260, BOT, "imem_addr", "b")
dot(260, 610)
wire([(260, 610), (330, 610), (330, BOT)])
port(330, BOT, "pc_current", "b")
wire([(410, BOT), (410, 480), (470, 480)], w=2.4)
port(410, BOT, "imem_rdata", "b")
text(404, 640, "imem_rdata", 10, anchor="end")
text(418, 472, "instr", 10, anchor="start")
rect(180, 1720, 300, 110, GRAY, BLACK, 1.6)
text(330, 1760, "Instruction memory", 14, weight="bold")
text(330, 1780, "soc.v (combinational read)", 11, color="#555")
text(330, 1800, "imem_rdata = ram[imem_addr]", 11, family="monospace")
wire([(260, BOT + 26), (260, 1720)])
wire([(410, 1720), (410, BOT + 26)])
port(CORE[0], 1000, "clk", "l")
port(CORE[0], 1040, "reset", "l")
text(30, 1066, "→ every register", 9, anchor="start", color="#555")

# ---------------------------------------------------------------- decode
XB = 470                       # instruction bus
wire([(XB, 360), (XB, 1500)], w=3, arrow=False)


def tap(y, lbl, x2, arrow=True):
    wire([(XB, y), (x2, y)], BLACK, 1.4, arrow)
    text(XB + 6, y - 4, lbl, 9, anchor="start")


# imm_gen
tap(380, "[31:0]", 580)
add('<ellipse cx="630" cy="380" rx="50" ry="22" fill="white" stroke="#111" stroke-width="1.6"/>')
text(630, 385, "imm_gen", 12, weight="bold")
wire([(680, 380), (975, 380)], arrow=False)
text(760, 374, "imm", 11, weight="bold")
dot(975, 380)

# register file
rect(760, 440, 150, 260, "white", BLACK, 1.8)
text(835, 560, "regfile", 15, weight="bold")
text(835, 576, "x0..x31", 10, color="#555")
text(835, 590, "read: comb.", 9, color="#555")
text(835, 602, "write: posedge clk", 9, color="#555")
tap(470, "[19:15] rs1", 760)
tap(520, "[24:20] rs2", 760)
tap(580, "[11:7] rd", 760)
for yy, s in ((470, "rs1"), (520, "rs2"), (580, "rd"), (630, "wdata"), (675, "we")):
    text(766, yy + 4, s, 9, anchor="start")
text(904, 474, "rdata1", 9, anchor="end")
text(904, 644, "rdata2", 9, anchor="end")
wire([(740, Y_WB), (740, 630), (760, 630)], w=1.8)
text(736, 1500, "wb_data", 10, anchor="end", weight="bold")
# reg_we = reg_we_raw & ~stall
gate_and(700, 662, 28, 28)
cwire([(728, 676), (760, 676)])
for yy, s in ((668, "reg_we_raw"), (684, "~stall")):
    cwire([(688, yy), (700, yy)])
    tag(686, yy, s, BLUE, anchor="end")
ctl(744, 706, "reg_we", size=10)
# register outputs
wire([(910, 470), (940, 470)], arrow=False)
dot(940, 470)
text(925, 464, "reg_rdata1", 9)
wire([(910, 640), (955, 640)], arrow=False)
dot(955, 640)
text(930, 634, "reg_rdata2", 9)

# other instruction fields
tap(1440, "[31:20] csr_addr", 1100)
tag(1102, 1440, "csr_addr")
tap(1470, "[19:15] rs1 (zimm)", 1150)

# decoder / control
rect(520, 760, 200, 650, "white", BLUE, 1.8)
text(620, 782, "Decoder / control", 14, weight="bold", color=BLUE)
for yy, s, n in ((820, "[6:0]", "opcode"), (850, "[14:12]", "funct3"), (880, "[31:25]", "funct7"),
                 (910, "[31:20]", "instr[31:20]")):
    tap(yy, s, 520)
    text(526, yy + 4, n, 9, anchor="start")
dec = ["is_rtype", "is_muldiv", "is_alu_r", "is_op_imm", "is_load", "is_store", "is_branch", "is_jal",
       "is_jalr", "is_lui", "is_auipc", "is_system", "is_csr", "is_priv", "is_ecall", "is_ebreak",
       "is_mret", "alu_src", "alu_ctl", "mem_read", "mem_write", "csr_cmd", "csr_use_imm",
       "reg_we_raw", "wb_sel"]
for i, s in enumerate(dec):
    yy = 812 + i * 23
    text(712, yy + 4, s, 10, anchor="end", color=BLUE, family="monospace")
    cwire([(720, yy), (734, yy)])
text(530, 1395, "outputs are used by name", 9, anchor="start", color=BLUE)
text(530, 1380, "(blue labels at each unit)", 9, anchor="start", color=BLUE)
text(530, 975, "is_csr = is_system & funct3≠0", 8, anchor="start", color="#555")
text(530, 987, "is_ecall/ebreak/mret: priv +", 8, anchor="start", color="#555")
text(530, 999, "  instr[31:20] = 000/001/302", 8, anchor="start", color="#555")
text(530, 1011, "alu_ctl: R=10, OP-IMM=11, else 00", 8, anchor="start", color="#555")
text(530, 1023, "csr_cmd = is_csr ? funct3[1:0] : 0", 8, anchor="start", color="#555")
text(530, 1035, "csr_use_imm = funct3[2]", 8, anchor="start", color="#555")
text(530, 1047, "mem_read = is_load", 8, anchor="start", color="#555")
text(530, 1059, "mem_write = is_store", 8, anchor="start", color="#555")
text(530, 1071, "wb_sel: load=1 jal/jalr=2", 8, anchor="start", color="#555")
text(530, 1083, "  auipc=3 csr=4 muldiv=5 else 0", 8, anchor="start", color="#555")

# ---------------------------------------------------------------- execute
# operand muxes
mux(1000, 450, 26, 70, [(470, "rs1"), (505, "0")])
wire([(940, 470), (1000, 470)])
text(990, 505, "0", 11, anchor="end")
wire([(992, 505), (1000, 505)])
ctl(1013, 538, "is_lui", size=10)
cwire([(1013, 530), (1013, 515)])
mux(1000, 620, 26, 80, [(640, "rs2"), (680, "imm")])
wire([(955, 640), (1000, 640)])
wire([(975, 380), (975, 680), (1000, 680)])
dot(975, 680)
ctl(1013, 718, "alu_src", size=10)
cwire([(1013, 710), (1013, 692)])
# ALU + alu_control
alu(1080, 440, 82, 280, "ALU")
wire([(1026, 485), (1080, 485)])
text(1053, 480, "alu_a", 9)
wire([(1026, 660), (1080, 660)])
text(1053, 655, "alu_b", 9)
rect(1060, 360, 130, 44, "white", BLACK, 1.6)
text(1125, 378, "alu_control", 12, weight="bold")
text(1125, 393, "alu_ctl, funct3, funct7", 8.5, color="#555")
cwire([(1121, 404), (1121, 462)])
ctl(1126, 430, "alu_op", anchor="start", size=10)
text(1170, 574, "alu_result", 11, anchor="start", weight="bold")
wire([(1162, 580), (2260, 580)])
text(1100, 752, "alu_zero (unused)", 8, color="#888")

# AGU
adder(1080, 770, 44, 70)
text(1102, 860, "AGU (agu.v)", 10, weight="bold")
wire([(940, 470), (940, 785), (1080, 785)])
wire([(975, 680), (975, 825), (1080, 825)])
wire([(1124, 805), (1220, 805)], w=1.8, arrow=False)
dot(1220, 805)
text(1132, 799, "agu_addr = mem_addr", 10, anchor="start", weight="bold")
ctl(1102, 874, "`ifdef NO_AGU: mem_addr = alu_result", size=8, color="#888")
wire([(1220, 805), (1780, 805)], w=1.8)
# jalr target
wire([(1220, 805), (1220, 330), (1600, 330)])
text(1226, 346, "jalr_target = mem_addr & ~1", 9, anchor="start")

# pc + imm
adder(1120, 240, 40, 70)
wire([(975, 380), (975, 295), (1120, 295)])
dot(975, 380)
wire([(1160, 275), (1600, 275)])
text(1240, 269, "pc_plus_imm", 11, anchor="start", weight="bold")

# branch unit
rect(1250, 440, 150, 64, "white", BLACK, 1.6)
text(1325, 458, "branch_unit", 12, weight="bold")
text(1325, 472, "beq bne blt bge bltu bgeu", 8.5, color="#555")
wire([(940, 470), (940, 425), (1236, 425), (1236, 462), (1250, 462)])
text(1240, 418, "reg_rdata1", 8, anchor="end")
wire([(955, 640), (955, 735), (1240, 735), (1240, 484), (1250, 484)])
ctl(1325, 520, "funct3", size=9)
cwire([(1325, 514), (1325, 504)])
gate_and(1470, 455, 30, 32)
cwire([(1400, 465), (1470, 465)])
text(1436, 459, "branch_take", 8.5, color=BLUE)
cwire([(1456, 480), (1470, 480)], arrow=True)
tag(1454, 480, "is_branch", BLUE, anchor="end")
cwire([(1500, 471), (1514, 471)], arrow=False)
tag(1516, 471, "take_branch", BLUE)

# next_pc mux + select
mux(1600, 180, 32, 230, [(200, "pc+4"), (275, "pc+imm"), (330, "jalr"), (365, "mepc"), (395, "mtvec")])
wire([(1632, 296), (1660, 296)], arrow=False)
text(1636, 290, "next_pc", 10, anchor="start", weight="bold")
rect(1700, 150, 360, 82, "white", BLUE, 1.5)
text(1880, 166, "next_pc select", 12, weight="bold", color=BLUE)
for i, s in enumerate(("next_pc = trap ? mtvec_out : is_mret ? mepc_out",
                       "        : is_jalr ? jalr_target",
                       "        : (is_jal | take_branch) ? pc_plus_imm",
                       "        : pc_plus4")):
    text(1708, 182 + i * 12, s, 8.6, anchor="start", family="monospace")
cwire([(1700, 165), (1616, 165), (1616, 182)])
# CSR outputs to next_pc
wire([(1490, 1100), (1560, 1100), (1560, 365), (1600, 365)])
wire([(1490, 1140), (1575, 1140), (1575, 395), (1600, 395)])

# trap logic
rect(760, 1180, 250, 64, "white", BLUE, 1.4)
for i, s in enumerate(("trap = (is_ecall | is_ebreak) & ~stall",
                       "trap_cause = is_ecall ? 11 : is_ebreak ? 3 : 0",
                       "trap_pc = pc")):
    text(766, 1196 + i * 14, s, 8.6, anchor="start", family="monospace")
text(885, 1172, "trap logic", 11, weight="bold", color=BLUE)

# csr_wval mux
mux(1150, 1040, 24, 60, [(1055, "rs1"), (1085, "zimm")])
wire([(940, 785), (940, 1055), (1150, 1055)])
wire([(1150, 1470), (1140, 1470), (1140, 1085), (1150, 1085)], arrow=True)
ctl(1162, 1116, "csr_use_imm", size=9)
cwire([(1162, 1108), (1162, 1094)])
wire([(1174, 1070), (1270, 1070)])
text(1200, 1064, "csr_wval", 9)
dot(940, 785)

# CSR file
rect(1270, 990, 220, 180, "white", BLACK, 1.8)
text(1380, 1008, "csr (csr.v)", 12, weight="bold")
text(1380, 1021, "mstatus mie mtvec mscratch mepc", 8, color="#555")
text(1380, 1031, "mcause mtval mip mcycle mhartid", 8, color="#555")
csr_in = [(1045, "csr_en", "is_csr & ~stall"), (1058, "csr_addr", None), (1070, "csr_wval", None),
          (1083, "csr_cmd", "csr_cmd"), (1096, "trap", "trap"), (1109, "trap_cause", "trap_cause"),
          (1122, "trap_pc", "trap_pc"), (1135, "trap_val", "0"), (1148, "mret", "is_mret & ~stall")]
for yy, p, lbl in csr_in:
    text(1276, yy + 3, p, 8.5, anchor="start")
    if lbl:
        cwire([(1256, yy), (1270, yy)])
        ctl(1254, yy + 3, lbl, anchor="end", size=8.5)
wire([(1258, 1058), (1270, 1058)])
text(1254, 1061, "csr_addr", 8.5, anchor="end")
for yy, p in ((1050, "csr_rdata"), (1100, "mepc_out"), (1140, "mtvec_out")):
    text(1484, yy + 3, p, 8.5, anchor="end")
wire([(1490, 1050), (1530, 1050), (1530, 980), (1680, 980)])
tag(1682, 980, "csr_rdata")
text(1520, 1116, "mepc_out", 9, anchor="start")
text(1580, 1156, "mtvec_out", 9, anchor="start")

# muldiv + control
rect(1270, 1210, 220, 70, "white", BLACK, 1.8)
text(1380, 1228, "muldiv (muldiv.v)", 12, weight="bold")
text(1380, 1241, "shift-add / restoring div, ~34 clk", 8.5, color="#555")
for yy, p in ((1252, "start"), (1263, "op"), (1274, "a  b")):
    text(1276, yy, p, 8.5, anchor="start")
ctl(1262, 1255, "md_start", anchor="end", size=8.5)
ctl(1262, 1266, "funct3", anchor="end", size=8.5)
text(1262, 1277, "reg_rdata1, reg_rdata2", 8.5, anchor="end")
for yy, p in ((1252, "result"), (1263, "busy"), (1274, "done")):
    text(1484, yy, p, 8.5, anchor="end")
wire([(1490, 1249), (1530, 1249)], arrow=False)
tag(1532, 1249, "md_result")
cwire([(1490, 1263), (1502, 1263)], arrow=False)
ctl(1505, 1266, "md_busy", anchor="start", size=8.5)
cwire([(1490, 1274), (1502, 1274)], arrow=False)
ctl(1505, 1281, "md_done", anchor="start", size=8.5)
rect(1270, 1300, 330, 62, "white", BLUE, 1.4)
for i, s in enumerate(("md_start = is_muldiv & ~md_started & ~md_busy & ~md_done",
                       "md_started: set on md_start, cleared on md_done (reg)",
                       "stall    = is_muldiv & ~md_done   (holds pc, blocks writes)")):
    text(1276, 1316 + i * 14, s, 8.4, anchor="start", family="monospace")
cwire([(1600, 1340), (1614, 1340)], arrow=False)
tag(1616, 1340, "stall", BLUE)

# ---------------------------------------------------------------- memory
rect(1780, 700, 220, 260, "white", BLACK, 1.8)
text(1890, 720, "lsu (lsu.v)", 13, weight="bold")
text(1890, 735, "store: be = f(funct3, addr[1:0])", 9, color="#555")
text(1890, 747, "mem_wdata = store_data << 8·addr[1:0]", 9, color="#555")
text(1890, 932, "load: byte/half select by addr[1:0]", 9, color="#555")
text(1890, 944, "+ sign/zero extend (funct3)", 9, color="#555")
for yy, p in ((770, "store_data"), (805, "addr"), (830, "funct3"), (850, "mem_read"), (870, "mem_write")):
    text(1786, yy + 4, p, 9, anchor="start")
wire([(1240, 735), (1740, 735), (1740, 770), (1780, 770)])
text(1500, 729, "reg_rdata2 (store data)", 10)
cwire([(1766, 830), (1780, 830)])
ctl(1764, 834, "funct3", anchor="end", size=9)
cwire([(1766, 850), (1780, 850)])
ctl(1764, 854, "mem_read", anchor="end", size=9)
# dmem_we = mem_write & ~stall
gate_and(1690, 1090, 28, 28)
for yy, s in ((1096, "mem_write"), (1112, "~stall")):
    cwire([(1678, yy), (1690, yy)])
    tag(1676, yy, s, BLUE, anchor="end")
cwire([(1718, 1104), (1770, 1104), (1770, 870), (1780, 870)])
dot(1770, 1104, BLUE)
text(1690, 1140, "dmem_we = mem_write & ~stall", 9, color=BLUE)
# ports
dot(1760, 805)
wire([(1760, 805), (1760, BOT)])
port(1760, BOT, "dmem_addr", "b")
cwire([(1770, 1104), (1830, 1104), (1830, BOT)])
port(1830, BOT, "dmem_we", "b")
wire([(1900, 960), (1900, BOT)])
port(1900, BOT, "dmem_wdata", "b")
text(1904, 976, "mem_wdata", 9, anchor="start")
wire([(1975, 960), (1975, BOT)])
port(1975, BOT, "dmem_be", "b")
text(1979, 990, "be", 9, anchor="start")
wire([(2060, BOT), (2060, 950), (2000, 950)])
port(2060, BOT, "dmem_rdata", "b")
text(2004, 966, "mem_rdata", 9, anchor="start")
text(1996, 900, "load_result", 9, anchor="end")
wire([(2000, 905), (2140, 905), (2140, 620), (2260, 620)])
rect(1700, 1720, 380, 110, GRAY, BLACK, 1.6)
text(1890, 1756, "Data memory", 14, weight="bold")
text(1890, 1776, "soc.v (comb. read, byte-enabled write @clk)", 11, color="#555")
text(1890, 1796, "+ MMIO: 0x10000000 putc, 0x10000004 tohost/halt", 10, color="#555")
for x in (1760, 1900, 1975):
    wire([(x, BOT + 26), (x, 1720)])
wire([(1830, BOT + 26), (1830, 1720)], BLUE, 1.2, dash="5,3")
wire([(2060, 1720), (2060, BOT + 26)])

# ---------------------------------------------------------------- write back
mux(2260, 560, 36, 260, [(580, "alu 0"), (620, "load 1"), (660, "pc+4 2"), (700, "pc+imm 3"),
                         (740, "csr 4"), (780, "md 5")])
for yy, s in ((660, "pc_plus4"), (700, "pc_plus_imm"), (740, "csr_rdata"), (780, "md_result")):
    wire([(2246, yy), (2260, yy)])
    tag(2244, yy, s, anchor="end")
ctl(2278, 838, "wb_sel", size=10)
cwire([(2278, 830), (2278, 812)])
wire([(2296, 690), (2340, 690), (2340, Y_WB), (740, Y_WB)], w=1.8)
text(2346, 684, "wb_data", 12, anchor="start", weight="bold")
text(1500, Y_WB - 6, "wb_data → register file (written at the rising edge, if reg_we)", 11, weight="bold")
# halt
gate_and(2400, 1000, 28, 28)
for yy, s in ((1006, "is_ebreak"), (1022, "~stall")):
    cwire([(2388, yy), (2400, yy)])
    tag(2386, yy, s, BLUE, anchor="end")
rect(2470, 990, 72, 48, "white", BLACK, 1.6, rx=4)
text(2506, 1018, "halted_r", 11, weight="bold")
clk_mark(2506, 1038)
cwire([(2428, 1014), (2470, 1014)])
wire([(2542, 1014), (W - 40, 1014)])
port(W - 40, 1014, "halted", "r")

# ---------------------------------------------------------------- legend
lx, ly = 600, 1712
rect(lx - 12, ly - 22, 1000, 196, "#fafafa", "#bbb", 1.2)
text(lx, ly - 2, "Legend", 14, anchor="start", weight="bold")
for i, (c, s, d, w) in enumerate([(BLACK, "data", None, 1.6), (BLUE, "control (selects, enables)", "5,3", 1.4)]):
    wire([(lx, ly + 20 + i * 22), (lx + 40, ly + 20 + i * 22)], c, w, arrow=False, dash=d)
    text(lx + 50, ly + 24 + i * 22, s, 12, anchor="start")
rect(lx, ly + 58, 40, 16, GRAY, BLACK, 1.2, rx=2)
text(lx + 50, ly + 71, "memory in soc.v (outside the core)", 12, anchor="start")
add(f'<rect x="{lx+15}" y="{ly+84}" width="10" height="10" fill="#111"/>')
text(lx + 50, ly + 94, "core port (riscv_core I/O)", 12, anchor="start")
tag(lx, ly + 114, "name")
text(lx + 50, ly + 118, "joins every label/tag with the same name", 12, anchor="start")
text(lx + 420, ly + 24, "Clock period must fit the slowest instruction end to end:", 11, anchor="start")
text(lx + 420, ly + 42, "lw: pc → imem → regfile → AGU → dmem → load extend → wb mux → regfile", 11,
     anchor="start")
text(lx + 420, ly + 60, "add: pc → imem → regfile → ALU → wb mux → regfile", 11, anchor="start")
text(lx + 420, ly + 86, "stall (mul/div) holds pc and blocks reg_we, dmem_we, CSR", 11, anchor="start")
text(lx + 420, ly + 104, "writes, trap, mret and halt until md_done.", 11, anchor="start")
text(lx + 420, ly + 130, "Compare: docs/pipeline_datapath.svg (5-stage version).", 11, anchor="start")

save("single_cycle_full.svg")
check_signals("riscv_core.v", "single_cycle_full.svg")
