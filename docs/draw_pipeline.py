#!/usr/bin/env python3
"""draw_pipeline.py — complete schematic of the 5-stage pipeline (riscv_pipe.v).

    python3 docs/draw_pipeline.py        # -> docs/pipeline_datapath.svg

Every signal of riscv_pipe.v appears, under the same name as in the RTL:
pipeline-register fields (ifid_*, idex_*, exmem_*, memwb_*), the inputs and
outputs of every unit, the hazard / forwarding / redirect logic and the
core's ports. Conventions (also in the legend):
  black          data
  blue dashed    control (select lines, enables)
  purple         ex_redirect: PC redirect + flush
  orange         forwarding paths into EX
  yellow bars    pipeline registers, one labelled row per field
  name in a dashed tag at the end of a wire  ->  same signal as every other
                 tag/label with that name (used instead of very long wires)
"""
import os

from schem import *  # noqa: F403  (shared drawing helpers)

W, H = 3240, 2140
# ---------------------------------------------------------------- geometry
BAR_TOP, BAR_BOT = 270, 1550
X_IFID, X_IDEX, X_EXMEM, X_MEMWB = 480, 1130, 2170, 2740
BW = 92                                   # bar width
CORE = (18, 70, W - 40, 1700)             # x, y, w, h of the riscv_core boundary
BOT = CORE[1] + CORE[3]                   # y of the bottom boundary (1770)

# rows (y) of the pipeline-register fields; a value keeps its row across bars
R = dict(pc=330, imm=395, rs1_val=475, rs2_val=615, rs1=730, rs2=760, csr_addr=820,
         alu_op=900, alu_src=960, is_lui=990, is_auipc=1020, is_branch=1050, is_jal=1080,
         is_jalr=1110, is_csr=1140, is_muldiv=1170, is_ecall=1200, is_mret=1230,
         is_fencei=1260, reg_we=1300, mem_read=1330, mem_write=1360, is_ebreak=1390,
         funct3=1440, valid=1480, rd=1520,
         instr=520, result=590, store_data=690, addr=750, mresult=600)


def bar(x, name, fields, top_note=None):
    rect(x, BAR_TOP, BW, BAR_BOT - BAR_TOP, BAR_FILL, BAR_LINE, 2.2, rx=3)
    text(x + BW / 2, BAR_TOP + 22, name, 14, weight="bold", color="#7a5c00")
    for yy, lbl in fields:
        add(f'<line x1="{x}" y1="{yy+13}" x2="{x+BW}" y2="{yy+13}" stroke="#e0c66a" stroke-width="0.8"/>')
        text(x + BW / 2, yy + 4, lbl, 10, family="monospace")
    clk_mark(x + BW / 2, BAR_BOT)
    text(x + BW / 2, BAR_BOT + 14, "clk", 9, color="#555")


# ---------------------------------------------------------------- header
svg_open(W, H, "RV32IM 5-stage pipeline — riscv_pipe.v (module riscv_core)",
         "IF → ID → EX → MEM → WB.  Every signal name below is the name used in the RTL.  "
         "Pipeline registers (yellow) load on the rising edge of clk; reset clears every *_valid bit, pc, "
         "halted_r, md_started and the CSR / muldiv state.")

# core boundary
rect(*CORE, fill="none", stroke="#888", sw=1.5, rx=10, dash="10,6")
text(CORE[0] + CORE[2] - 12, CORE[1] + 18, "riscv_core  (riscv_pipe.v)", 13, anchor="end", color="#888",
     weight="bold")

# stage titles (just above the bars)
for xc, name in ((160, "IF  fetch"), (900, "ID  decode / register read"),
                 (1700, "EX  execute"), (2352, "MEM  memory"), (3090, "WB  write back")):
    text(xc, 1594, name, 16, weight="bold", color="#7a5c00")

# ---------------------------------------------------------------- pipeline register bars
bar(X_IFID, "IF/ID", [(R["pc"], "ifid_pc"), (R["instr"], "ifid_instr"), (R["valid"], "ifid_valid")])
bar(X_IDEX, "ID/EX", [(R[k], "idex_" + k) for k in
                      ("pc", "imm", "rs1_val", "rs2_val", "rs1", "rs2", "csr_addr", "alu_op", "alu_src",
                       "is_lui", "is_auipc", "is_branch", "is_jal", "is_jalr", "is_csr", "is_muldiv",
                       "is_ecall", "is_mret", "is_fencei", "reg_we", "mem_read", "mem_write",
                       "is_ebreak", "funct3", "valid", "rd")])
bar(X_EXMEM, "EX/MEM", [(R["result"], "exmem_result"), (R["store_data"], "exmem_store_data"),
                        (R["addr"], "exmem_addr")] +
    [(R[k], "exmem_" + k) for k in ("reg_we", "mem_read", "mem_write", "is_ebreak", "funct3", "valid", "rd")])
bar(X_MEMWB, "MEM/WB", [(R["mresult"], "memwb_result")] +
    [(R[k], "memwb_" + k) for k in ("reg_we", "is_ebreak", "valid", "rd")])

# ---------------------------------------------------------------- top band: redirect / stall
Y_RED, Y_TGT, Y_STALL = 92, 118, 146
# ex_redirect (purple) from the redirect logic in EX
wire([(1770, 150), (1770, Y_RED), (112, Y_RED), (112, 372)], PURPLE, 2.0)
text(1400, Y_RED - 6, "ex_redirect  (pc ← ex_target; flush = clear ifid_valid and idex_valid only, "
     "see the valid gates at the bottom)", 12, color=PURPLE, weight="bold")
# stall (blue) from the OR gate in ID
gate_or(1060, 165, 34, 30)
text(1077, 212, "stall", 11, color=BLUE, weight="bold")
cwire([(970, 172), (1062, 172)])
ctl(1016, 167, "load_use", size=10)
cwire([(1046, 190), (1062, 190)])
tag(1044, 190, "md_stall", BLUE, anchor="end")
cwire([(1094, 180), (1104, 180), (1104, Y_STALL), (188, Y_STALL), (188, 393)])
dot(X_IFID + 62, Y_STALL, BLUE)
cwire([(X_IFID + 62, Y_STALL), (X_IFID + 62, BAR_TOP)])
ctl(X_IFID + 68, 240, "hold if stall", anchor="start")
ctl(X_IFID + 68, 254, "(all fields)", anchor="start")
ctl(600, Y_STALL - 5, "stall = md_stall | load_use   (hold pc and IF/ID)", anchor="start", size=11)
# ID/EX and EX/MEM control notes
ctl(X_IDEX + 24, 242, "fields: hold only if md_stall", anchor="end")
ctl(X_IDEX + 24, 256, "bubble: idex_valid gate (bottom)", anchor="end")
ctl(X_EXMEM + 46, 242, "fields: load every cycle", size=10)
ctl(X_EXMEM + 46, 256, "valid: gate (bottom)", size=10)

# ---------------------------------------------------------------- IF
# PC mux: pc+4 / ex_target / pc (hold)
mux(90, 372, 30, 140, [(400, "if pc+4"), (440, "ex_target"), (490, "pc (hold)")])
ctl(105, 528, "sel: ex_redirect > stall", size=9)
rect(160, 395, 56, 90, "white", BLACK, 1.8, rx=4)
text(188, 438, "pc", 15, weight="bold")
clk_mark(188, 485)
ctl(188, 503, "reset → 0", size=9)
wire([(120, 442), (160, 442)])
wire([(216, 442), (260, 442)], arrow=False)
dot(260, 442)
# pc fans out: IF/ID pc, pc+4 adder, hold input, imem_addr, pc_current
wire([(260, 442), (260, 315), (300, 315)])
dot(260, R["pc"])
wire([(260, R["pc"]), (X_IFID, R["pc"])])
text(380, R["pc"] - 5, "pc", 10)
adder(300, 300, 40, 70)
text(285, 360, "4", 12)
wire([(292, 356), (300, 356)])
wire([(340, 335), (370, 335), (370, 286), (66, 286), (66, 400), (90, 400)])
text(372, 300, "pc + 4", 10, anchor="start")
wire([(260, 442), (260, 560), (72, 560), (72, 490), (90, 490)])
dot(260, 560)
# ex_target into the PC mux (from EX, along the top band)
wire([(2064, 362), (2090, 362), (2090, Y_TGT), (52, Y_TGT), (52, 440), (90, 440)])
text(1500, Y_TGT - 5, "ex_target", 12, weight="bold")
# imem interface
wire([(260, 560), (260, BOT)])
port(260, BOT, "imem_addr", "b")
dot(260, 600)
wire([(260, 600), (330, 600), (330, BOT)])
port(330, BOT, "pc_current", "b")
wire([(420, BOT), (420, R["instr"]), (X_IFID, R["instr"])])
port(420, BOT, "imem_rdata", "b")
text(426, 640, "imem_rdata", 10, anchor="start")
# ifid_valid <- 1
wire([(440, R["valid"]), (X_IFID, R["valid"])])
text(436, R["valid"] - 26, "ifid_valid ←", 10, anchor="end", color=PURPLE)
text(436, R["valid"] - 13, "ex_redirect ? 0 :", 10, anchor="end", color=PURPLE)
text(436, R["valid"] + 4, "stall ? hold : 1", 10, anchor="end", color=PURPLE)
# instruction memory (outside the core)
rect(180, 1830, 300, 110, GRAY, BLACK, 1.6)
text(330, 1870, "Instruction memory", 14, weight="bold")
text(330, 1890, "soc.v (combinational read)", 11, color="#555")
text(330, 1910, "imem_rdata = ram[imem_addr]", 11, family="monospace")
wire([(260, BOT + 26), (260, 1830)])
wire([(420, 1830), (420, BOT + 26)])
text(345, 1806, "(pc_current → testbench)", 9, color="#555")

# clk / reset ports
port(CORE[0], 1000, "clk", "l")
port(CORE[0], 1040, "reset", "l")
text(30, 1066, "→ every register", 9, anchor="start", color="#555")

# ---------------------------------------------------------------- ID
XB = X_IFID + BW + 30          # instruction bus x (602)
wire([(X_IFID + BW, R["instr"]), (XB, R["instr"])], w=3, arrow=False)
wire([(XB, 395), (XB, 1530)], w=3, arrow=False)
text(XB - 4, 512, "instr", 10, anchor="end")
# ifid_pc straight through to idex_pc
wire([(X_IFID + BW, R["pc"]), (X_IDEX, R["pc"])])
text(XB + 10, R["pc"] - 5, "ifid_pc", 10, anchor="start")
# ifid_valid straight through
gate_and(1076, 1452, 34, 52)
wire([(X_IFID + BW, 1462), (1076, 1462)])
text(1000, 1457, "ifid_valid", 10)
for yy, s_, c in ((1478, "~ex_redirect", PURPLE), (1494, "~load_use", BLUE)):
    cwire([(1062, yy), (1076, yy)]) if c == BLUE else wire([(1062, yy), (1076, yy)], PURPLE, 1.4)
    tag(1060, yy, s_, c, anchor="end")
wire([(1110, 1478), (1120, 1478), (1120, R["valid"]), (X_IDEX, R["valid"])])


def tap(y, lbl, x2, arrow=True, color=BLACK):
    wire([(XB, y), (x2, y)], color, 1.4, arrow)
    text(XB + 6, y - 4, lbl, 9, anchor="start", color=color)


# immediate generator
tap(395, "[31:0]", 690)
add('<ellipse cx="740" cy="395" rx="50" ry="22" fill="white" stroke="#111" stroke-width="1.6"/>')
text(740, 400, "imm_gen", 12, weight="bold")
wire([(790, 395), (X_IDEX, 395)])
text(900, 389, "id_imm", 10)

# register file
rect(740, 455, 140, 225, "white", BLACK, 1.8)
text(810, 560, "regfile", 15, weight="bold")
text(810, 576, "x0..x31", 10, color="#555")
text(810, 590, "read: comb.", 9, color="#555")
text(810, 602, "write: posedge clk", 9, color="#555")
tap(R["rs1_val"], "[19:15] id_rs1", 740)
tap(545, "[24:20] id_rs2", 740)
for yy, s in ((R["rs1_val"], "rs1"), (545, "rs2"), (600, "rd"), (640, "wdata"), (665, "we")):
    text(746, yy + 4, s, 9, anchor="start")
text(874, R["rs1_val"] + 4, "rdata1", 9, anchor="end")
text(874, R["rs2_val"] + 4, "rdata2", 9, anchor="end")
# WB -> ID bypass muxes
mux(930, 455, 26, 60, [(R["rs1_val"], "rf"), (505, "wb")])
mux(930, 595, 26, 60, [(R["rs2_val"], "rf"), (645, "wb")])
wire([(880, R["rs1_val"]), (930, R["rs1_val"])])
text(905, R["rs1_val"] - 5, "rf_rdata1", 9)
wire([(880, R["rs2_val"]), (930, R["rs2_val"])])
text(905, R["rs2_val"] - 5, "rf_rdata2", 9)
wire([(956, 485), (1000, 485), (1000, R["rs1_val"]), (X_IDEX, R["rs1_val"])])
text(1060, R["rs1_val"] - 5, "id_rs1_val", 10)
wire([(956, 625), (1000, 625), (1000, R["rs2_val"]), (X_IDEX, R["rs2_val"])])
text(1060, R["rs2_val"] - 5, "id_rs2_val", 10)
ctl(943, 532, "wb_we & wb_rd≠0", size=8)
ctl(943, 542, "& wb_rd==id_rs1", size=8)
ctl(943, 672, "wb_we & wb_rd≠0", size=8)
ctl(943, 682, "& wb_rd==id_rs2", size=8)
cwire([(943, 524), (943, 512)])
cwire([(943, 664), (943, 652)])
# register-file write port and bypass inputs come from WB (bottom band)
Y_WBD, Y_WBRD, Y_WBWE, Y_FWDM = 1628, 1654, 1680, 1712
wire([(690, Y_WBD), (690, 640), (740, 640)])
wire([(705, Y_WBRD), (705, 600), (740, 600)])
cwire([(720, Y_WBWE), (720, 665), (740, 665)])
for yy in (505, 645):
    wire([(916, yy), (930, yy)])
    tag(914, yy, "wb_data", anchor="end")
for x, s_, c in ((690, "wb_data", BLACK), (705, "wb_rd", BLACK), (720, "wb_we", BLUE)):
    add(f'<text x="{x-4}" y="1560" font-size="10" fill="{c}" transform="rotate(-90 {x-4} 1560)">{s_}</text>')

# field taps that go straight into ID/EX
tap(R["rs1"], "[19:15] id_rs1", X_IDEX)
tap(R["rs2"], "[24:20] id_rs2", X_IDEX)
tap(R["csr_addr"], "[31:20] csr_addr", X_IDEX)
tap(R["funct3"], "[14:12] funct3", X_IDEX)
tap(R["rd"], "[11:7] id_rd", X_IDEX)

# alu_control
rect(930, 878, 130, 44, "white", BLACK, 1.6)
text(995, 896, "alu_control", 12, weight="bold")
text(995, 912, "funct3, funct7[5], alu_ctl", 8.5, color="#555")
tap(886, "[14:12] [31:25]", 930)
wire([(1060, R["alu_op"]), (X_IDEX, R["alu_op"])])
text(1095, R["alu_op"] - 5, "id_alu_op", 9)

# main decoder
rect(760, 940, 150, 470, "white", BLUE, 1.8)
text(835, 962, "Decoder", 14, weight="bold", color=BLUE)
text(835, 978, "(control)", 10, color=BLUE)
for yy, s in ((1000, "[6:0] opcode"), (1030, "[14:12] funct3"), (1060, "[31:25] funct7"),
              (1090, "[31:20] imm/sys")):
    tap(yy, s, 760)
text(835, 1150, "is_rtype is_muldiv", 9, color="#555")
text(835, 1163, "is_alu_r is_op_imm", 9, color="#555")
text(835, 1176, "is_load is_store", 9, color="#555")
text(835, 1189, "is_system is_csr", 9, color="#555")
text(835, 1202, "is_priv ...", 9, color="#555")
text(835, 1230, "alu_ctl:", 9, color="#555")
text(835, 1243, "R=10 OP-IMM=11 else 00", 9, color="#555")
text(835, 1270, "id_reg_we = alu_r|op_imm", 9, color="#555")
text(835, 1283, "|load|jal|jalr|lui|auipc", 9, color="#555")
text(835, 1296, "|csr|muldiv", 9, color="#555")
dec_out = [("alu_src", "alu_src"), ("is_lui", "is_lui"), ("is_auipc", "is_auipc"),
           ("is_branch", "is_branch"), ("is_jal", "is_jal"), ("is_jalr", "is_jalr"),
           ("is_csr", "is_csr"), ("is_muldiv", "is_muldiv"), ("is_ecall", "is_ecall"),
           ("is_mret", "is_mret"), ("is_fencei", "is_fencei"), ("reg_we", "id_reg_we"),
           ("mem_read", "is_load"), ("mem_write", "is_store"), ("is_ebreak", "is_ebreak")]
for k, s in dec_out:
    cwire([(910, R[k]), (X_IDEX, R[k])])
    ctl(1000, R[k] - 3, s, size=9)
# alu_ctl to alu_control
cwire([(900, 940), (900, 930), (950, 930), (950, 922)])
ctl(956, 936, "alu_ctl", anchor="start", size=9)

# hazard detection (load-use)
rect(636, 160, 338, 88, "white", BLUE, 1.6)
text(805, 178, "Hazard detection (load-use)", 12, weight="bold", color=BLUE)
for i, s in enumerate(("load_use = ifid_valid & idex_valid & idex_mem_read",
                       "  & idex_rd ≠ 0 & (idex_rd == id_rs1 | idex_rd == id_rs2)",
                       "inputs: ifid_valid, id_rs1, id_rs2 (ID) and",
                       "idex_valid, idex_mem_read, idex_rd (ID/EX)")):
    text(642, 196 + i * 13, s, 8.6, anchor="start", family="monospace")

# ---------------------------------------------------------------- EX
XE = X_IDEX + BW              # 1222: right edge of ID/EX
# forwarding muxes A (rs1) and B (rs2)
mux(1310, 450, 26, 95, [(R["rs1_val"], "id"), (505, "mem"), (530, "wb")], ORANGE)
mux(1310, 590, 26, 95, [(R["rs2_val"], "id"), (645, "mem"), (670, "wb")], ORANGE)
wire([(XE, R["rs1_val"]), (1310, R["rs1_val"])])
wire([(XE, R["rs2_val"]), (1310, R["rs2_val"])])
# forwarding sources (orange): exmem_result and wb_data (= memwb_result)
wire([(2278, R["result"]), (2278, Y_FWDM), (1262, Y_FWDM), (1262, 645), (1310, 645)], ORANGE, 1.8)
dot(1262, 645, ORANGE)
wire([(1262, 645), (1262, 505), (1310, 505)], ORANGE, 1.8)
wire([(1282, Y_WBD), (1282, 670), (1310, 670)], ORANGE, 1.8)
dot(1282, 670, ORANGE)
wire([(1282, 670), (1282, 530), (1310, 530)], ORANGE, 1.8)
dot(1282, Y_WBD, ORANGE)
text(1700, Y_FWDM - 5, "exmem_result  (forward from MEM, distance 1)", 11, color=ORANGE, weight="bold")
text(1700, Y_WBD - 5, "wb_data = memwb_result  (forward from WB, distance 2; and WB → register file)",
     11, color=ORANGE, weight="bold")
# forwarding unit
rect(1292, 856, 214, 118, "white", ORANGE, 1.6)
text(1399, 872, "Forwarding unit", 12, weight="bold", color=ORANGE)
for i, s in enumerate(("fwd_mem = exmem_valid & exmem_reg_we",
                       "        & ~exmem_mem_read & exmem_rd≠0",
                       "fwd_wb  = memwb_valid & memwb_reg_we",
                       "        & memwb_rd≠0",
                       "sel A: fwd_mem & exmem_rd==idex_rs1 ? mem",
                       "     : fwd_wb & memwb_rd==idex_rs1 ? wb : id",
                       "sel B: same with idex_rs2")):
    text(1298, 886 + i * 12, s, 7.8, anchor="start", family="monospace")
wire([(XE, R["rs1"]), (1240, R["rs1"]), (1240, 920), (1292, 920)])
wire([(XE, R["rs2"]), (1252, R["rs2"]), (1252, 945), (1292, 945)])
text(1246, 914, "idex_rs1", 8, anchor="start")
text(1258, 958, "idex_rs2", 8, anchor="start")
cwire([(1323, 856), (1323, 680)])
cwire([(1350, 856), (1350, 560), (1323, 560), (1323, 540)])
ctl(1354, 600, "sel A", anchor="start", size=9)
ctl(1300, 700, "sel B", anchor="end", size=9)
text(1345, 480, "ex_rs1", 10, anchor="start", weight="bold")
text(1345, 620, "ex_rs2", 10, anchor="start", weight="bold")

# ex_rs1 / ex_rs2 nodes
wire([(1336, 497), (1380, 497)], arrow=False)
dot(1380, 497)
wire([(1336, 637), (1392, 637)], arrow=False)
dot(1392, 637)

# imm and pc rows from ID/EX
wire([(XE, R["imm"]), (1415, R["imm"])], arrow=False)
dot(1415, R["imm"])
wire([(XE, R["pc"]), (1425, R["pc"])], arrow=False)
dot(1425, R["pc"])

# ALU operand muxes
mux(1440, 467, 24, 60, [(482, "rs1"), (512, "0")])
wire([(1380, 497), (1380, 482), (1440, 482)])
text(1428, 512, "0", 11, anchor="end")
wire([(1430, 512), (1440, 512)])
ctl(1452, 540, "idex_is_lui", size=9)
cwire([(1452, 532), (1452, 522)])
mux(1440, 600, 24, 76, [(620, "rs2"), (660, "imm")])
wire([(1392, 637), (1392, 620), (1440, 620)])
wire([(1415, R["imm"]), (1415, 660), (1440, 660)])
ctl(1452, 690, "idex_alu_src", size=9)
cwire([(1452, 682), (1452, 671)])
# ALU
alu(1500, 450, 82, 250, "ALU")
wire([(1464, 497), (1500, 497)])
text(1482, 492, "alu_a", 9)
wire([(1464, 638), (1500, 638)])
text(1482, 633, "alu_b", 9)
ctl(1541, 442, "idex_alu_op", size=9)
cwire([(1541, 445), (1541, 465)])
text(1590, 570, "alu_result", 10, anchor="start")
wire([(1582, 575), (2010, 575)])
text(1520, 716, "(zero unused)", 8, color="#888")

# AGU
adder(1500, 725, 44, 70)
text(1522, 812, "AGU (agu.v)", 10, weight="bold")
wire([(1380, 497), (1380, 740), (1500, 740)])
wire([(1415, 660), (1415, 780), (1500, 780)])
dot(1415, 660)
wire([(1544, R["addr"]), (X_EXMEM, R["addr"])])
text(1620, R["addr"] - 5, "mem_addr = agu_addr", 10, anchor="start")
dot(1600, R["addr"])
wire([(1600, R["addr"]), (1600, 452), (1940, 452), (1940, 430), (1960, 430)])
text(1606, 466, "jalr_target = agu_addr & ~1", 9, anchor="start")
ctl(1522, 826, "`ifdef NO_AGU: mem_addr = alu_result", size=8, color="#888")

# store data: ex_rs2 -> exmem_store_data
wire([(1392, 637), (1392, R["store_data"]), (X_EXMEM, R["store_data"])])
text(1700, R["store_data"] - 5, "ex_rs2  (store data)", 10)

# pc + 4 and pc + imm (EX)
adder(1460, 285, 40, 60)
adder(1460, 350, 40, 60)
wire([(1425, R["pc"]), (1425, 297), (1460, 297)])
wire([(1425, R["pc"]), (1425, 362), (1460, 362)])
text(1450, 337, "4", 11, anchor="end")
wire([(1452, 333), (1460, 333)])
wire([(1415, R["imm"]), (1415, 398), (1460, 398)])
wire([(1500, 315), (1960, 315)])
text(1520, 309, "ex_pc_plus4", 10, anchor="start")
wire([(1500, 380), (1960, 380)])
text(1520, 374, "ex_pc_imm", 10, anchor="start")
dot(1640, 315)
wire([(1640, 315), (1640, 500), (2010, 500)])
dot(1660, 380)
wire([(1660, 380), (1660, 530), (2010, 530)])

# target mux
mux(1960, 290, 32, 160, [(315, "pc+4"), (345, "mepc"), (380, "pc+imm"), (405, "mtvec"), (430, "jalr")])
wire([(1992, 362), (2064, 362)], arrow=False)
text(2000, 356, "ex_target", 10, anchor="start", weight="bold")
ctl(1986, 282, "sel", anchor="start", size=9)

# redirect logic
rect(1560, 150, 420, 110, "white", PURPLE, 1.6)
text(1770, 165, "Redirect logic (EX)", 12, weight="bold", color=PURPLE)
for i, s in enumerate(("ex_take     = idex_is_jal | idex_is_jalr | (idex_is_branch & branch_take)",
                       "ex_redirect = idex_valid & (ex_take | idex_is_ecall | idex_is_ebreak",
                       "                           | idex_is_mret | idex_is_fencei)",
                       "ex_trap = idex_valid & (idex_is_ecall | idex_is_ebreak)",
                       "ex_mret = idex_valid & idex_is_mret",
                       "target sel: ex_trap ? mtvec : idex_is_mret ? mepc : idex_is_jalr ? jalr",
                       "          : (jal | branch & take) ? pc+imm : pc+4 (fence.i)")):
    text(1566, 180 + i * 11.5, s, 7.9, anchor="start", family="monospace")
cwire([(1976, 260), (1976, 292)])
cwire([(1640, 278), (1640, 262)])
tag(1600, 285, "branch_take", BLUE)

# branch unit
rect(1700, 840, 150, 62, "white", BLACK, 1.6)
text(1775, 858, "branch_unit", 12, weight="bold")
text(1775, 873, "beq bne blt bge bltu bgeu", 8.5, color="#555")
for yy, s in ((858, "ex_rs1"), (876, "ex_rs2")):
    wire([(1676, yy), (1700, yy)])
    tag(1674, yy, s, anchor="end")
ctl(1775, 920, "idex_funct3", size=9)
cwire([(1775, 912), (1775, 902)])
cwire([(1850, 871), (1868, 871)], arrow=False)
tag(1870, 871, "branch_take", BLUE)

# CSR file
rect(1700, 940, 200, 196, "white", BLACK, 1.8)
text(1800, 958, "csr (csr.v)", 12, weight="bold")
text(1800, 971, "mstatus mie mtvec mscratch mepc", 8, color="#555")
text(1800, 981, "mcause mtval mip mcycle mhartid", 8, color="#555")
csr_in = [("csr_en", "idex_valid & idex_is_csr"), ("csr_addr", "idex_csr_addr"),
          ("csr_cmd", "idex_funct3[1:0]"), ("csr_wval", "csr_wval (mux)"),
          ("trap", "ex_trap"), ("trap_cause", "idex_is_ecall ? 11 : 3"),
          ("trap_pc", "idex_pc"), ("trap_val", "0"), ("mret", "ex_mret")]
for i, (p, s) in enumerate(csr_in):
    yy = 998 + i * 15
    text(1706, yy + 3, p, 8.5, anchor="start")
    if p == "csr_wval":
        wire([(1600, yy), (1700, yy)])
    else:
        cwire([(1690, yy), (1700, yy)], arrow=False)
        ctl(1688, yy + 3, s, anchor="end", size=8.5)
for yy, p in ((1000, "csr_rdata"), (1060, "mepc_out"), (1100, "mtvec_out")):
    text(1894, yy + 3, p, 8.5, anchor="end")
# csr_wval mux
mux(1560, 1022, 22, 48, [(1035, "rs1"), (1058, "zimm")])
wire([(1582, 1046), (1600, 1046), (1600, 1043)], arrow=False)
for yy, s in ((1035, "ex_rs1"), (1058, "idex_rs1 (zimm)")):
    wire([(1546, yy), (1560, yy)])
    tag(1544, yy, s, anchor="end")
ctl(1571, 1086, "idex_funct3[2]", size=8.5)
cwire([(1571, 1078), (1571, 1066)])
# CSR outputs: csr_rdata -> ex_result mux, mepc/mtvec -> target mux
wire([(1900, 1000), (1930, 1000), (1930, 620), (2010, 620)])
text(1934, 990, "csr_rdata", 9, anchor="start")
wire([(1900, 1060), (1915, 1060), (1915, 345), (1960, 345)])
text(1919, 1074, "mepc_out", 9, anchor="start")
wire([(1900, 1100), (1902, 1100), (1902, 405), (1960, 405)])
text(1906, 1116, "mtvec_out", 9, anchor="start")

# muldiv
rect(1700, 1160, 200, 66, "white", BLACK, 1.8)
text(1800, 1178, "muldiv (muldiv.v)", 12, weight="bold")
text(1800, 1191, "shift-add / restoring div, ~34 clk", 8.5, color="#555")
for yy, p in ((1200, "start"), (1212, "op"), (1224, "a  b")):
    text(1706, yy, p, 8.5, anchor="start")
ctl(1690, 1203, "md_start", anchor="end", size=8.5)
ctl(1690, 1215, "idex_funct3", anchor="end", size=8.5)
text(1690, 1227, "ex_rs1, ex_rs2", 8.5, anchor="end")
for yy, p in ((1200, "result"), (1213, "busy"), (1224, "done")):
    text(1894, yy, p, 8.5, anchor="end")
wire([(1900, 1197), (1945, 1197), (1945, 660), (2010, 660)])
text(1949, 1190, "md_result", 9, anchor="start")
# md control
rect(1700, 1236, 290, 46, "white", BLUE, 1.4)
for i, s in enumerate(("ex_is_md = idex_valid & idex_is_muldiv",
                       "md_start = ex_is_md & ~md_started & ~md_busy & ~md_done",
                       "md_stall = ex_is_md & ~md_done   (md_started: reg)")):
    text(1706, 1249 + i * 12, s, 7.8, anchor="start", family="monospace")
cwire([(1990, 1259), (2004, 1259)], arrow=False)
tag(2006, 1259, "md_stall", BLUE)

# ex_result mux
mux(2010, 482, 34, 200, [(500, "pc+4"), (530, "pc+imm"), (575, "alu"), (620, "csr"), (660, "md")])
wire([(2044, R["result"]), (X_EXMEM, R["result"])])
text(2050, R["result"] - 5, "ex_result", 10, anchor="start", weight="bold")
ctl(2027, 700, "jal|jalr / auipc / csr / muldiv", size=8.5)
cwire([(2027, 692), (2027, 668)])

# pass-through rows ID/EX -> EX/MEM (and their EX uses)
gate_and(2116, 1462, 30, 36)
wire([(XE, R["valid"]), (1236, R["valid"]), (1236, 1472), (2116, 1472)], "#444", 1.2)
cwire([(2102, 1490), (2116, 1490)])
tag(2100, 1490, "~md_stall", BLUE, anchor="end")
wire([(2146, 1480), (X_EXMEM, R["valid"])])
text(1800, 1467, "idex_valid", 9, color="#444")
for k in ("reg_we", "mem_read", "mem_write", "is_ebreak", "funct3", "rd"):
    wire([(XE, R[k]), (X_EXMEM, R[k])], "#444", 1.2)
# control fields used inside EX: short stubs, consumers name them (idex_*)
for k in ("alu_op", "alu_src", "is_lui", "is_auipc", "is_branch", "is_jal", "is_jalr", "is_csr",
          "is_muldiv", "is_ecall", "is_mret", "is_fencei", "csr_addr"):
    cwire([(XE, R[k]), (XE + 14, R[k])])
text(1236, 1290, "idex_* control fields → used in EX by name", 9, anchor="start", color=BLUE)
text(1600, 1424, "funct3 / valid / rd / reg_we / mem_* / is_ebreak travel on to EX/MEM", 9, color="#444")

# ---------------------------------------------------------------- MEM
XM = X_EXMEM + BW              # 2262
XO = 2278                      # orange: exmem_result forwarding vertical
# exmem_result node (forwarding source)
wire([(XM, R["result"]), (XO, R["result"])], arrow=False)
dot(XO, R["result"], ORANGE)
wire([(XO, R["result"]), (2665, R["result"])])
text(2450, R["result"] - 5, "exmem_result", 10)
# LSU
rect(2420, 620, 220, 250, "white", BLACK, 1.8)
text(2530, 640, "lsu (lsu.v)", 13, weight="bold")
text(2530, 655, "store: be = f(funct3, addr[1:0]),", 9, color="#555")
text(2530, 667, "mem_wdata = store_data << 8·addr[1:0]", 9, color="#555")
text(2540, 760, "load: byte/half select", 9, color="#555")
text(2540, 772, "by addr[1:0] + sign/zero", 9, color="#555")
text(2540, 784, "extend (funct3)", 9, color="#555")
for yy, p_ in ((R["store_data"], "store_data"), (R["addr"], "addr"), (730, "funct3"),
               (800, "mem_read"), (840, "mem_write")):
    text(2426, yy + 4, p_, 9, anchor="start")
wire([(XM, R["store_data"]), (2420, R["store_data"])])
text(2340, R["store_data"] - 5, "exmem_store_data", 9)
wire([(XM, R["addr"]), (2420, R["addr"])])
dot(2300, R["addr"])
text(2360, R["addr"] - 5, "exmem_addr", 9)
cwire([(XM, R["funct3"]), (2320, R["funct3"]), (2320, 730), (2420, 730)])
cwire([(XM, R["mem_read"]), (2335, R["mem_read"]), (2335, 800), (2420, 800)])
# mem_we = exmem_valid & exmem_mem_write
gate_and(2365, 1352, 30, 30)
cwire([(XM, R["mem_write"]), (2365, R["mem_write"])])
dot(2350, R["valid"], BLUE)
cwire([(2350, R["valid"]), (2350, 1374), (2365, 1374)])
cwire([(2395, 1367), (2405, 1367), (2405, 840), (2420, 840)])
text(2410, 1342, "mem_we", 10, anchor="start", color=BLUE, weight="bold")
text(2410, 1328, "= exmem_valid & exmem_mem_write", 8.5, anchor="start", color=BLUE)
dot(2405, 1367, BLUE)
# memory interface ports
wire([(2300, R["addr"]), (2300, BOT)])
port(2300, BOT, "dmem_addr", "b")
cwire([(2405, 1367), (2405, BOT)])
port(2405, BOT, "dmem_we", "b")
wire([(2480, 870), (2480, BOT)])
port(2480, BOT, "dmem_wdata", "b")
text(2484, 886, "mem_wdata", 9, anchor="start")
wire([(2550, 870), (2550, BOT)])
port(2550, BOT, "dmem_be", "b")
text(2554, 886, "be", 9, anchor="start")
wire([(2620, BOT), (2620, 870)])
port(2620, BOT, "dmem_rdata", "b")
text(2624, 900, "mem_rdata", 9, anchor="start")
# load_result -> mem_result mux
text(2634, 714, "load_result", 9, anchor="end")
wire([(2640, 710), (2652, 710), (2652, 630), (2665, 630)])
mux(2665, 570, 30, 80, [(R["result"], "exmem"), (630, "load")])
wire([(2695, R["mresult"]), (X_MEMWB, R["mresult"])])
text(2718, R["mresult"] - 6, "mem_result", 8, weight="bold")
ctl(2680, 668, "exmem_mem_read", size=9)
cwire([(2680, 660), (2680, 646)])
# pass-through rows EX/MEM -> MEM/WB
for k in ("reg_we", "is_ebreak", "valid", "rd"):
    wire([(XM, R[k]), (X_MEMWB, R[k])], "#444", 1.2)
text(2560, 1424, "exmem_funct3 / mem_read / mem_write end in MEM", 9, color="#444")
# data memory (outside)
rect(2270, 1830, 380, 110, GRAY, BLACK, 1.6)
text(2460, 1866, "Data memory", 14, weight="bold")
text(2460, 1886, "soc.v (comb. read, byte-enabled write @clk)", 11, color="#555")
text(2460, 1906, "+ MMIO: 0x10000000 putc, 0x10000004 tohost/halt", 10, color="#555")
for x in (2300, 2405, 2480, 2550):
    wire([(x, BOT + 26), (x, 1830)], BLUE if x == 2405 else BLACK, dash="5,3" if x == 2405 else None)
wire([(2620, 1830), (2620, BOT + 26)])

# ---------------------------------------------------------------- WB
XW = X_MEMWB + BW              # 2832
wire([(XW, R["mresult"]), (2900, R["mresult"])], arrow=False)
dot(2900, R["mresult"])
text(2905, R["mresult"] - 6, "wb_data = memwb_result", 10, anchor="start", weight="bold")
wire([(2900, R["mresult"]), (2900, Y_WBD), (690, Y_WBD)])
# wb_we
gate_and(2880, 1286, 30, 30)
cwire([(XW, R["reg_we"]), (2880, R["reg_we"])])
cwire([(2860, R["valid"]), (2860, 1310), (2880, 1310)])
dot(2860, R["valid"], BLUE)
cwire([(2910, 1301), (2960, 1301), (2960, Y_WBWE), (720, Y_WBWE)])
text(2916, 1294, "wb_we = memwb_valid & memwb_reg_we", 10, anchor="start", color=BLUE, weight="bold")
# wb_rd
wire([(XW, R["rd"]), (2930, R["rd"]), (2930, Y_WBRD), (705, Y_WBRD)])
text(2970, 1560, "wb_rd = memwb_rd", 10, anchor="start", weight="bold")
# halt
gate_and(2880, 1376, 30, 30)
cwire([(XW, R["is_ebreak"]), (2880, R["is_ebreak"])])
cwire([(XW, R["valid"]), (2860, R["valid"])], arrow=False)
cwire([(2860, R["valid"]), (2860, 1400), (2880, 1400)])
rect(3010, 1366, 70, 50, "white", BLACK, 1.6, rx=4)
text(3045, 1392, "halted_r", 11, weight="bold")
clk_mark(3045, 1416)
cwire([(2910, 1391), (3010, 1391)])
text(2916, 1438, "memwb_valid & memwb_is_ebreak", 9, anchor="start", color=BLUE)
wire([(3080, 1391), (W - 40, 1391)])
port(W - 40, 1391, "halted", "r")
text(2902, R["mresult"] + 22, "(also: forwarding source, orange)", 9, anchor="start", color=ORANGE)
text(1000, Y_WBRD - 5, "wb_rd", 10)
text(1000, Y_WBWE - 5, "wb_we", 10, color=BLUE)
text(1000, Y_WBD - 5, "wb_data", 10)

# ---------------------------------------------------------------- legend / notes
lx, ly = 640, 1800
rect(lx - 12, ly - 22, 1000, 318, "#fafafa", "#bbb", 1.2)
text(lx, ly - 2, "Legend", 14, anchor="start", weight="bold")
items = [(BLACK, "data", None, 1.6), (BLUE, "control (selects, enables)", "5,3", 1.4),
         (PURPLE, "ex_redirect: PC redirect; flush clears ifid_valid, idex_valid", None, 2.0),
         (ORANGE, "forwarding into EX (exmem_result, wb_data)", None, 2.0)]
for i, (c, s, d, w) in enumerate(items):
    wire([(lx, ly + 20 + i * 22), (lx + 40, ly + 20 + i * 22)], c, w, arrow=False, dash=d)
    text(lx + 50, ly + 24 + i * 22, s, 12, anchor="start")
rect(lx, ly + 102, 40, 16, BAR_FILL, BAR_LINE, 1.5, rx=2)
text(lx + 50, ly + 115, "pipeline register: one row per field (name = RTL name)", 12, anchor="start")
rect(lx, ly + 126, 40, 16, GRAY, BLACK, 1.2, rx=2)
text(lx + 50, ly + 139, "memory in soc.v (outside the core)", 12, anchor="start")
add(f'<rect x="{lx+15}" y="{ly+152}" width="10" height="10" fill="#111"/>')
text(lx + 50, ly + 162, "core port (riscv_core I/O)", 12, anchor="start")
tag(lx, ly + 182, "name")
text(lx + 50, ly + 186, "joins every label/tag with the same name", 12, anchor="start")
text(lx, ly + 214, "pc: reset > ex_redirect > stall(hold) > pc+4.   IF/ID fields load if !stall.   "
     "ID/EX fields load if !md_stall.   EX/MEM, MEM/WB fields load every cycle.", 11, anchor="start")
text(lx, ly + 232, "Valid bits: ifid ← ex_redirect ? 0 : stall ? hold : 1;  idex ← md_stall ? hold : "
     "ifid_valid & ~ex_redirect & ~load_use;  exmem ← idex_valid & ~md_stall;  memwb ← exmem_valid",
     11, anchor="start")
text(lx, ly + 254, "Penalties: taken branch / jal / jalr / trap / mret / fence.i = 2 cycles;  "
     "load-use = 1 cycle;  mul/div ≈ 34 cycles (EX holds)", 11, anchor="start")
text(lx, ly + 272, "x0 is never forwarded (rd ≠ 0); loads are not forwarded from EX/MEM "
     "(load-use stall instead).", 11, anchor="start")
text(lx, ly + 290, "Flush / bubble clear only *_valid: a squashed slot carries garbage fields, harmless "
     "because every side effect is gated by valid.", 11, anchor="start")

save("pipeline_datapath.svg")
check_signals("riscv_pipe.v", "pipeline_datapath.svg")
