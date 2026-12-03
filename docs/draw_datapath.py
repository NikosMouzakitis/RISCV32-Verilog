#!/usr/bin/env python3
"""draw_datapath.py — textbook-style datapath figure of riscv_core.v.

    python3 docs/draw_datapath.py            # -> docs/single_cycle_datapath.svg      (baseline)
    python3 docs/draw_datapath.py --agu      # -> docs/single_cycle_agu_datapath.svg  (with AGU)

Plain SVG, no dependencies. Conventions (also drawn as a legend):
  black  = data paths          blue = control (from the decoder)
  red    = critical path (from LibreLane STA)
  green  = new in the AGU version (--agu)
  gray   = memories that live in soc.v, outside riscv_core
  a short wire ending in a  name tag  connects to the tag of the same name
  (used instead of long wires, as textbooks do, to keep the figure readable)
"""
import os
import sys

AGU = "--agu" in sys.argv

W, H = 1400, 960
out = []

BLACK, BLUE, RED, GRAY, GREEN = "#111", "#1f5fbf", "#d11", "#e6e6e6", "#1a8a3a"


def add(s):
    out.append(s)


def text(x, y, s, size=13, anchor="middle", color=BLACK, weight="normal", style="normal"):
    s = s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
    add(f'<text x="{x}" y="{y}" font-size="{size}" text-anchor="{anchor}" fill="{color}" '
        f'font-weight="{weight}" font-style="{style}">{s}</text>')


def wire(pts, color=BLACK, w=1.6, arrow=True, dash=None):
    d = " ".join(f"{x},{y}" for x, y in pts)
    m = ' marker-end="url(#arr-%s)"' % color.strip("#") if arrow else ""
    da = f' stroke-dasharray="{dash}"' if dash else ""
    add(f'<polyline points="{d}" fill="none" stroke="{color}" stroke-width="{w}"{m}{da}/>')


def dot(x, y, color=BLACK):
    add(f'<circle cx="{x}" cy="{y}" r="3.2" fill="{color}"/>')


def box(x, y, w, h, lines, fill="white", stroke=BLACK, size=14, sw=1.8):
    add(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="6" fill="{fill}" '
        f'stroke="{stroke}" stroke-width="{sw}"/>')
    n = len(lines)
    for i, ln in enumerate(lines):
        bold = "bold" if i == 0 else "normal"
        sz = size if i == 0 else size - 3
        text(x + w / 2, y + h / 2 + (i - (n - 1) / 2) * (size + 2) + 5, ln, sz, weight=bold)


def ellipse(cx, cy, rx, ry, lines, stroke=BLUE):
    add(f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}" fill="white" stroke="{stroke}" stroke-width="1.8"/>')
    n = len(lines)
    for i, ln in enumerate(lines):
        text(cx, cy + (i - (n - 1) / 2) * 15 + 5, ln, 13 if i == 0 else 11,
             weight="bold" if i == 0 else "normal", color=stroke)


def mux(x, y, w, h, labels, sw=1.8, stroke=BLACK):
    """labels: list of (y, text) for inputs, drawn inside on the left."""
    p = [(x, y), (x + w, y + h * 0.15), (x + w, y + h * 0.85), (x, y + h)]
    add('<polygon points="%s" fill="white" stroke="%s" stroke-width="%s"/>'
        % (" ".join(f"{a},{b}" for a, b in p), stroke, sw))
    for yy, t in labels:
        text(x + 4, yy + 4, t, 9, anchor="start")


def alu_shape(x, y, w, h, label, stroke=BLACK, sw=1.8, size=15):
    p = [(x, y), (x + w, y + h * 0.3), (x + w, y + h * 0.7), (x, y + h),
         (x, y + h * 0.58), (x + w * 0.28, y + h * 0.5), (x, y + h * 0.42)]
    add('<polygon points="%s" fill="white" stroke="%s" stroke-width="%s"/>'
        % (" ".join(f"{a},{b}" for a, b in p), stroke, sw))
    text(x + w * 0.62, y + h / 2 + 5, label, size, weight="bold")


def tag(x, y, s, color=BLACK, anchor="start"):
    """a name tag at the end of a stub wire"""
    w = 7 * len(s) + 10
    rx = x if anchor == "start" else x - w
    add(f'<rect x="{rx}" y="{y-9}" width="{w}" height="18" rx="9" fill="white" '
        f'stroke="{color}" stroke-width="1" stroke-dasharray="3,2"/>')
    text(rx + w / 2, y + 4, s, 11, color=color, style="italic")


def ctl(x, y, s, x2=None, y2=None, anchor="middle"):
    """a control input: blue label with a short arrow into (x2,y2)"""
    text(x, y, s, 11, anchor=anchor, color=BLUE, style="italic")
    if x2 is not None:
        # start the arrow on the side of the label that faces the target
        y1 = y - 13 if y2 < y else y + 4
        wire([(x, y1), (x2, y2)], BLUE, 1.3, dash="5,3")


# ------------------------------------------------------------------ header
add(f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" '
    f'font-family="Helvetica, Arial, sans-serif">')
add("<defs>")
for c in (BLACK, BLUE, RED, GREEN):
    add(f'<marker id="arr-{c.strip("#")}" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" '
        f'markerHeight="7" orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="{c}"/></marker>')
add("</defs>")
add(f'<rect width="{W}" height="{H}" fill="white"/>')
text(30, 34, "RV32IM single-cycle datapath" + (" with AGU" if AGU else "") + " — riscv_core.v", 22, anchor="start", weight="bold")
text(30, 56, "every instruction except mul/div completes in one clock cycle; "
     "all state (PC, registers, data memory, CSRs) updates on the same rising edge",
     12, anchor="start", color="#555")

# ------------------------------------------------------------------ PC + fetch
box(70, 420, 50, 100, ["PC"])
add('<polyline points="85,520 95,508 105,520" fill="none" stroke="#111" stroke-width="1.4"/>')  # clock
ctl(95, 580, "stall: hold", 95, 524)
wire([(120, 470), (190, 470)])
dot(140, 470)
text(146, 486, "imem_addr", 9, anchor="start")

box(190, 400, 110, 150, ["Instruction", "Memory", "", "(soc.v)"], fill=GRAY)
wire([(300, 475), (340, 475)], RED, w=3, arrow=False)
text(305, 467, "instr", 10, anchor="start")

# instruction bus and field taps
wire([(340, 185), (340, 655)], w=3, arrow=False)
wire([(340, 475), (340, 390)], RED, w=3, arrow=False)
wire([(340, 185), (452, 185)])
text(345, 164, "[6:0] [14:12]", 10, anchor="start")
text(345, 178, "[31:25]", 10, anchor="start")
for yy, lbl in ((390, "[19:15] rs1"), (430, "[24:20] rs2"), (470, "[11:7] rd")):
    c = RED if yy == 390 else BLACK          # rs1 field is the start of the critical path
    wire([(340, yy), (430, yy)], c, 2.6 if c == RED else 1.6)
    text(347, yy - 5, lbl, 10, anchor="start", color=c)
wire([(340, 640), (430, 640)])
text(347, 635, "[31:0]", 10, anchor="start")

# ------------------------------------------------------------------ control
ellipse(520, 185, 68, 40, ["Control", "decode (is_*)"])
text(520, 245, "drives every blue signal", 10, color=BLUE, style="italic")

# ------------------------------------------------------------------ register file
box(430, 370, 150, 180, ["Registers", "x0..x31", "(regfile.v)"])
for yy, s in ((390, "rs1"), (430, "rs2"), (470, "rd"), (530, "wdata")):
    text(436, yy + 4, s, 10, anchor="start")
text(574, 394, "rdata1", 10, anchor="end")
text(574, 499, "rdata2", 10, anchor="end")
ctl(505, 350, "reg_we & ~stall", 505, 368)

# immediate generator
ellipse(490, 640, 58, 26, ["Imm Gen"], stroke=BLACK)

# ------------------------------------------------------------------ ALU operand muxes
mux(630, 372, 24, 60, [(390, "rs1"), (420, "0")])
ctl(642, 450, "is_lui", 642, 424)
mux(630, 478, 24, 72, [(495, "rs2"), (535, "imm")])
ctl(642, 568, "alu_src", 642, 545)

# rdata1 -> alu_a mux (critical path starts in the register file)
if AGU:
    wire([(580, 390), (600, 390)], RED, 2.6, arrow=False)
    wire([(600, 390), (630, 390)])
else:
    wire([(580, 390), (630, 390)], RED, 2.6)
dot(600, 390)
# rdata2 -> alu_b mux
wire([(580, 495), (630, 495)])
dot(615, 495)
# imm -> alu_b mux
wire([(548, 640), (590, 640), (590, 535), (630, 535)])
dot(590, 640)

# ------------------------------------------------------------------ ALU
alu_shape(700, 370, 80, 180, "ALU", stroke=BLACK if AGU else RED, sw=1.8 if AGU else 2.4)
wire([(654, 402), (700, 402)], *((BLACK, 1.6) if AGU else (RED, 2.6)))
wire([(654, 514), (700, 514)])
ellipse(740, 605, 52, 22, ["ALU ctl", "alu_ctl, funct3/7"])
wire([(740, 583), (740, 527)], BLUE, 1.3, dash="5,3")
if AGU:
    text(786, 452, "alu_result", 10, anchor="start")
    wire([(780, 460), (830, 460)], arrow=False)
else:
    text(786, 452, "alu_result", 10, anchor="start", color=RED)
    wire([(780, 460), (830, 460)], RED, 2.6, arrow=False)
    dot(830, 460, RED)

# ------------------------------------------------------------------ branch unit
box(640, 268, 110, 52, ["Branch Unit", "rs1 ? rs2 (funct3)"], size=13)
wire([(600, 390), (600, 285), (640, 285)])
wire([(615, 495), (615, 305), (640, 305)])
wire([(750, 280), (775, 280)], BLUE, 1.3, dash="5,3", arrow=False)
text(778, 284, "take", 11, anchor="start", color=BLUE, style="italic")

# ------------------------------------------------------------------ next-PC logic (top)
# pc+4 adder
alu_shape(200, 210, 40, 70, "+", size=16)
wire([(140, 470), (140, 224), (200, 224)])
text(180, 270, "4", 13)
wire([(186, 266), (200, 266)])
dot(140, 224)
wire([(240, 245), (280, 245), (280, 110), (1000, 110)])
dot(280, 245)
text(246, 238, "pc+4", 10, anchor="start")
wire([(280, 245), (280, 300)], arrow=False)
tag(280, 312, "pc+4", anchor="middle" if False else "start")

# pc + imm adder (branch / jal target, also auipc result)
wire([(140, 224), (140, 90), (840, 90), (840, 164), (860, 164)])
dot(140, 224)
text(600, 84, "pc", 10)
alu_shape(860, 150, 40, 70, "+", size=16)
wire([(590, 640), (590, 668), (820, 668), (820, 206), (860, 206)])
text(825, 690, "imm", 10, anchor="start")
dot(820, 291)
wire([(900, 185), (940, 185), (940, 155), (1000, 155)])
dot(920, 185)
wire([(920, 185), (920, 138)], arrow=False)
tag(920, 128, "pc+imm")

if not AGU:
    # jalr adder: (rs1 + imm) & ~1
    alu_shape(860, 237, 40, 70, "+", size=16)
    wire([(600, 285), (600, 251), (860, 251)])
    dot(600, 285)
    wire([(820, 291), (860, 291)])
    wire([(900, 272), (950, 272), (950, 200), (1000, 200)])
    text(905, 290, "& ~1", 10, anchor="start")
else:
    # AGU (agu.v): the dedicated rs1 + imm adder. It replaces the old jalr adder
    # and also produces dmem_addr and the LSU's addr[1:0].
    alu_shape(860, 237, 40, 70, "+", stroke=RED, sw=2.4, size=16)
    text(880, 232, "AGU (agu.v)", 12, color=GREEN, weight="bold")
    text(880, 322, "rs1 + imm", 10, color=GREEN)
    wire([(600, 390), (600, 251), (860, 251)], RED, 2.6)    # rs1 (critical path)
    dot(600, 285)
    wire([(820, 291), (860, 291)])                            # imm
    wire([(900, 272), (925, 272)], RED, 2.6, arrow=False)
    dot(925, 272, RED)
    wire([(925, 272), (950, 272), (950, 200), (1000, 200)])   # jalr target
    text(956, 216, "& ~1", 10, anchor="start")
    text(904, 266, "agu_addr", 10, anchor="start", color=RED)

# next_pc mux
mux(1000, 92, 30, 230, [(110, "pc+4"), (155, "pc+imm"), (200, "jalr"), (245, "mepc"), (290, "mtvec")])
wire([(980, 245), (1000, 245)])
tag(978, 245, "mepc", anchor="end")
wire([(980, 290), (1000, 290)])
tag(978, 290, "mtvec", anchor="end")
ctl(940, 345, "pc_sel: trap / mret / jalr / jal | (branch & take)", anchor="start")
wire([(1015, 332), (1015, 305)], BLUE, 1.3, dash="5,3")
wire([(1030, 207), (1065, 207), (1065, 70), (40, 70), (40, 470), (70, 470)])
text(1070, 140, "next_pc", 11, anchor="start")

# ------------------------------------------------------------------ store side of LSU (critical path)
# rs2 (store data) to LSU, routed above the ALU
wire([(615, 305), (615, 345), (860, 345), (860, 425), (880, 425)])
dot(615, 305)
text(865, 395, "rs2", 10, anchor="start")
box(880, 400, 112, 110, ["LSU store", "wdata << 8·addr[1:0]", "be from funct3,", "addr[1:0]"],
    stroke=BLACK if AGU else RED, size=13, sw=1.8 if AGU else 2.4)
if AGU:
    # agu_addr -> dmem_addr (critical path ends at dmem_addr[31]); [1:0] -> LSU
    wire([(925, 272), (925, 365), (1010, 365), (1010, 400), (1030, 400)], RED, 2.6)
    text(953, 384, "dmem_addr", 10, anchor="start", color=RED)
    dot(945, 365, RED)
    wire([(945, 365), (945, 400)], GREEN, 2.2)
    text(941, 394, "[1:0]", 10, anchor="end", color=GREEN)
else:
    wire([(830, 460), (830, 485), (880, 485)], RED, 2.6)
    text(836, 500, "[1:0]", 10, anchor="start", color=RED)
    # full address to data memory
    wire([(830, 460), (830, 365), (1010, 365), (1010, 400), (1030, 400)])
    text(905, 360, "dmem_addr", 10, anchor="start")

# ------------------------------------------------------------------ data memory (external)
box(1030, 380, 120, 170, ["Data", "Memory", "", "(soc.v)"], fill=GRAY)
for yy, s in ((400, "addr"), (440, "wdata"), (480, "be")):
    text(1036, yy + 4, s, 9, anchor="start")
text(1144, 469, "rdata", 9, anchor="end")
wire([(992, 430), (1012, 430), (1012, 440), (1030, 440)], *((BLACK, 1.6) if AGU else (RED, 2.6)))
wire([(992, 480), (1030, 480)])
ctl(1090, 575, "dmem_we = mem_write & ~stall", 1090, 552)

# load side of LSU
box(1168, 330, 62, 84, ["Load", "extend", "lb/lh", "lbu/lhu"], size=12)
wire([(1150, 465), (1158, 465), (1158, 375), (1168, 375)])

# ------------------------------------------------------------------ writeback mux
mux(1290, 345, 34, 300, [(365, "load"), (465, "pc+4"), (510, "pc+imm"),
                         (555, "csr"), (595, "md"), (627, "alu")])
wire([(1230, 365), (1290, 365)])
for yy, s in ((465, "pc+4"), (510, "pc+imm"), (555, "csr_rdata"), (595, "md_result")):
    wire([(1278, yy), (1290, yy)])
    tag(1276, yy, s, anchor="end")
wire([(830, 460 if AGU else 485), (830, 640), (1270, 640), (1270, 627), (1290, 627)])
ctl(1307, 330, "wb_sel", 1307, 350)
# writeback to register file
wire([(1324, 495), (1350, 495), (1350, 905), (400, 905), (400, 530), (430, 530)])
text(1356, 700, "wb_data", 11, anchor="start")

# ------------------------------------------------------------------ muldiv + CSR (bottom)
box(660, 730, 150, 82, ["MulDiv", "multi-cycle (~35 clk)", "(muldiv.v)"], size=13)
wire([(600, 390), (600, 748), (660, 748)], arrow=True)
wire([(615, 495), (615, 790), (660, 790)])
wire([(810, 760), (818, 760)])
tag(820, 760, "md_result")
ctl(735, 852, "md_done -> stall = is_muldiv & ~md_done", None)

box(960, 720, 150, 110, ["CSR file", "mstatus mtvec mepc", "mcause mtval mcycle", "(csr.v)"], size=13)
mux(920, 745, 22, 50, [(760, "rs1"), (782, "zimm")])
wire([(600, 748), (600, 825), (900, 825), (900, 760), (920, 760)], arrow=True)
wire([(942, 770), (960, 770)])
ctl(1035, 862, "csr_cmd, trap (ecall/ebreak), mret", 1035, 832)
for yy, s in ((740, "csr_rdata"), (775, "mepc"), (810, "mtvec")):
    wire([(1110, yy), (1140, yy)])
    tag(1142, yy, s)

# ------------------------------------------------------------------ legend + critical path note
lx, ly = 40, 700
items = [(BLACK, "data", None), (BLUE, "control (from decode)", "5,3"),
         (RED, "critical path (STA)" if AGU else "store critical path (STA)", None)]
if AGU:
    items.append((GREEN, "new: AGU address path", None))
sh = 22 * (len(items) - 3)       # shift the rows below for the extra entry
add(f'<rect x="{lx-10}" y="{ly-22}" width="300" height="{170 + sh}" rx="6" fill="#fafafa" stroke="#bbb"/>')
text(lx, ly - 4, "Legend", 13, anchor="start", weight="bold")
for i, (c, s, d) in enumerate(items):
    wire([(lx, ly + 18 + i * 22), (lx + 40, ly + 18 + i * 22)], c, 2.4 if c in (RED, GREEN) else 1.6,
         arrow=False, dash=d)
    text(lx + 50, ly + 22 + i * 22, s, 12, anchor="start")
add(f'<rect x="{lx}" y="{ly+76+sh}" width="40" height="16" fill="{GRAY}" stroke="#111"/>')
text(lx + 50, ly + 88 + sh, "memory in soc.v (outside core)", 12, anchor="start")
tag(lx, ly + 116 + sh, "name")
text(lx + 50, ly + 120 + sh, "joins the tag of the same name", 12, anchor="start")

if AGU:
    text(30, 930, "Red = worst path at the typical corner (LibreLane STA, sky130, post-route): instr[19:15] -> register "
         "file read (rs1) -> AGU 32-bit add, carry chain to the top bits -> dmem_addr[30].", 12, anchor="start", color=RED)
    text(30, 948, "At the slow sign-off corner the worst path is not drawn and is unchanged by the AGU: rs2 -> register "
         "file read -> ALU -> writeback mux -> register file (rf.regs[14][31]).", 12, anchor="start", color=RED)
else:
    text(30, 945, "Critical path (LibreLane STA, sky130, post-route): instr[19:15] from imem -> register file read "
         "(rs1) -> ALU, whose result[0] also carries the slt/shift logic -> addr[1:0] -> LSU lane shift -> dmem_wdata.",
         12, anchor="start", color=RED)

add("</svg>")

here = os.path.dirname(os.path.abspath(__file__))
name = "single_cycle_agu_datapath.svg" if AGU else "single_cycle_datapath.svg"
with open(os.path.join(here, name), "w") as f:
    f.write("\n".join(out))
print("wrote docs/" + name)
