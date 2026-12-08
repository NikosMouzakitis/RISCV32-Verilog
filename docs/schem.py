"""schem.py — tiny SVG schematic toolkit shared by the docs/draw_*.py scripts.

Conventions used by all figures:
  black          data
  blue dashed    control (select lines, enables)
  purple         PC redirect / flush
  orange         forwarding (pipeline)
  red            critical path
  gray box       memory outside the core (soc.v)
  dashed tag     same signal as every other tag/label with that name
"""
import html
import os
import re

out = []

BLACK, BLUE, RED, GRAY, PURPLE, ORANGE = "#111", "#1f5fbf", "#d11", "#e6e6e6", "#7b2cbf", "#d9480f"
BAR_FILL, BAR_LINE = "#fff4cc", "#b08900"


def add(s):
    out.append(s)


def esc(s):
    return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


def text(x, y, s, size=12, anchor="middle", color=BLACK, weight="normal", style="normal", family=None):
    fam = f' font-family="{family}"' if family else ""
    add(f'<text x="{x}" y="{y}" font-size="{size}" text-anchor="{anchor}" fill="{color}" '
        f'font-weight="{weight}" font-style="{style}"{fam}>{esc(s)}</text>')


def wire(pts, color=BLACK, w=1.5, arrow=True, dash=None):
    d = " ".join(f"{x},{y}" for x, y in pts)
    m = ' marker-end="url(#arr-%s)"' % color.strip("#") if arrow else ""
    da = f' stroke-dasharray="{dash}"' if dash else ""
    add(f'<polyline points="{d}" fill="none" stroke="{color}" stroke-width="{w}"{m}{da}/>')


def cwire(pts, arrow=True):
    wire(pts, BLUE, 1.2, arrow, "5,3")


def dot(x, y, color=BLACK):
    add(f'<circle cx="{x}" cy="{y}" r="3.2" fill="{color}"/>')


def rect(x, y, w, h, fill="white", stroke=BLACK, sw=1.6, rx=6, dash=None):
    da = f' stroke-dasharray="{dash}"' if dash else ""
    add(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{fill}" '
        f'stroke="{stroke}" stroke-width="{sw}"{da}/>')


def box(x, y, w, h, title, sub=None, fill="white", stroke=BLACK, size=14):
    rect(x, y, w, h, fill, stroke)
    text(x + w / 2, y + 18, title, size, weight="bold")
    if sub:
        text(x + w / 2, y + 32, sub, 10, color="#555")


def mux(x, y, w, h, ins, color=BLACK):
    """ins: list of (y, label) drawn inside on the left."""
    p = [(x, y), (x + w, y + h * 0.15), (x + w, y + h * 0.85), (x, y + h)]
    add('<polygon points="%s" fill="white" stroke="%s" stroke-width="1.6"/>'
        % (" ".join(f"{a},{b}" for a, b in p), color))
    for yy, t in ins:
        text(x + 3, yy + 3, t, 8, anchor="start")


def adder(x, y, w, h, label="+"):
    p = [(x, y), (x + w, y + h * 0.3), (x + w, y + h * 0.7), (x, y + h),
         (x, y + h * 0.58), (x + w * 0.28, y + h * 0.5), (x, y + h * 0.42)]
    add('<polygon points="%s" fill="white" stroke="#111" stroke-width="1.6"/>'
        % " ".join(f"{a},{b}" for a, b in p))
    text(x + w * 0.64, y + h / 2 + 5, label, 14, weight="bold")


def alu(x, y, w, h, label):
    adder(x, y, w, h, "")
    text(x + w * 0.64, y + h / 2 + 5, label, 15, weight="bold")


def gate_and(x, y, w=30, h=30):
    add(f'<path d="M{x},{y} h{w/2} a{w/2},{h/2} 0 0 1 0,{h} h{-w/2} z" fill="white" '
        f'stroke="#111" stroke-width="1.5"/>')


def gate_or(x, y, w=32, h=30):
    add(f'<path d="M{x},{y} q{w*0.9},0 {w},{h/2} q{-w*0.1},{h/2} {-w},{h/2} q{w*0.3},{-h/2} 0,{-h} z" '
        f'fill="white" stroke="#111" stroke-width="1.5"/>')


def tag(x, y, s, color=BLACK, anchor="start"):
    w = 6.4 * len(s) + 10
    rx = x if anchor == "start" else x - w
    add(f'<rect x="{rx}" y="{y-8}" width="{w}" height="16" rx="8" fill="white" '
        f'stroke="{color}" stroke-width="1" stroke-dasharray="3,2"/>')
    text(rx + w / 2, y + 4, s, 10, color=color, style="italic")
    return rx, rx + w


def ctl(x, y, s, anchor="middle", size=10, color=BLUE):
    text(x, y, s, size, anchor=anchor, color=color, style="italic")


def clk_mark(x, y):
    add(f'<polyline points="{x-7},{y} {x},{y-9} {x+7},{y}" fill="none" stroke="#111" stroke-width="1.2"/>')


def port(x, y, name, side):
    """core port on the boundary; side = l/r/t/b (where the boundary is)."""
    add(f'<rect x="{x-5}" y="{y-5}" width="10" height="10" fill="#111"/>')
    if side == "b":
        text(x, y + 20, name, 11, weight="bold")
    elif side == "l":
        text(x + 10, y + 4, name, 11, anchor="start", weight="bold")
    elif side == "r":
        text(x + 9, y + 4, name, 11, anchor="start", weight="bold")


def svg_open(W, H, title, subtitle):
    add(f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" '
        f'font-family="Helvetica, Arial, sans-serif">')
    add("<defs>")
    for c in (BLACK, BLUE, RED, PURPLE, ORANGE):
        add(f'<marker id="arr-{c.strip("#")}" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" '
            f'markerHeight="7" orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="{c}"/></marker>')
    add("</defs>")
    add(f'<rect width="{W}" height="{H}" fill="white"/>')
    text(30, 34, title, 24, anchor="start", weight="bold")
    text(30, 56, subtitle, 12, anchor="start", color="#555")


def save(name):
    """close the SVG and write docs/<name>"""
    add("</svg>")
    here = os.path.dirname(os.path.abspath(__file__))
    with open(os.path.join(here, name), "w") as f:
        f.write("\n".join(out))
    print("wrote docs/" + name)


def check_signals(verilog, svg_name):
    """every signal declared in the RTL must appear as text in the figure"""
    here = os.path.dirname(os.path.abspath(__file__))
    v = re.sub(r"//.*", "", open(os.path.join(here, "..", verilog)).read())
    names = set(re.findall(r"(?:input|output)\s+(?:reg\s*)?(?:\[[^\]]*\])?\s*(\w+)", v))
    for stmt in v.split(";"):
        m = re.match(r"\s*(?:input|output|wire|reg)\b(.*)", stmt.strip(), re.S)
        if m:
            body = re.sub(r"\[[^\]]*\]", "", m.group(1)).split("=")[0]
            names |= {n for n in re.findall(r"[A-Za-z_]\w*", body) if n not in ("reg", "wire")}
    txt = " ".join(re.findall(r">([^<]*)<", html.unescape(open(os.path.join(here, svg_name)).read())))
    missing = sorted(n for n in names if not re.search(r"(?<!\w)" + re.escape(n) + r"(?!\w)", txt))
    print(f"{verilog}: {len(names)} signals, all in the figure" if not missing
          else f"{verilog}: MISSING from the figure: {missing}")
