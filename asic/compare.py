#!/usr/bin/env python3
"""compare.py — side-by-side comparison of two LibreLane runs of riscv_core.

    python3 asic/compare.py                 # the two newest runs (older = A)
    python3 asic/compare.py no_agu agu      # run tags (dirs under asic/runs/)
    python3 asic/compare.py A B --md        # Markdown tables (for docs/)
    make asic-compare A=no_agu B=agu

Reports, for each run:
  * which architecture it was built with (VERILOG_DEFINES) and the clock period
  * setup slack and approximate Fmax per corner (Fmax ~ 1 / (period - slack))
  * the worst path per corner (start -> end)
  * worst setup slack per *destination*, grouped by what the path feeds in the
    architecture (register file, PC, dmem_addr, dmem_wdata, ...). This is the
    view that shows what an architectural change moved: a group that gets
    faster was shortened, the group with the lowest slack sets Fmax.
  * area, cell counts, power and sign-off checks
"""
import csv
import glob
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
RUNS = os.path.join(HERE, "runs")

CORNERS = [
    ("nom_ff_n40C_1v95", "fast"),
    ("nom_tt_025C_1v80", "typical"),
    ("nom_ss_100C_1v60", "slow"),
    ("max_ss_100C_1v60", "slow, worst wires"),
]
SIGNOFF = "nom_ss_100C_1v60"

# endpoint name (port or flip-flop Q net) -> architectural destination
GROUPS = [
    (r"^rf\.regs", "register file (writeback)"),
    (r"^pc\b|^pc\[", "PC (next_pc)"),
    (r"^md\.", "muldiv registers"),
    (r"^csr0\.", "CSR registers"),
    (r"^dmem_addr", "dmem_addr (out)"),
    (r"^dmem_wdata", "dmem_wdata (out)"),
    (r"^dmem_be", "dmem_be (out)"),
    (r"^dmem_we", "dmem_we (out)"),
    (r"^imem_addr|^pc_current", "PC register (next_pc)"),
    (r"^halted", "halted (out)"),
]


def die(msg):
    sys.exit("compare.py: " + msg)


def resolve(name):
    for p in (name, os.path.join(RUNS, name)):
        if os.path.isfile(os.path.join(p, "final", "metrics.csv")):
            return os.path.abspath(p)
    die(f"no finished run '{name}' (looked for {name}/final/metrics.csv and under {RUNS})")


def newest_two():
    done = [d for d in glob.glob(os.path.join(RUNS, "*"))
            if os.path.isfile(os.path.join(d, "final", "metrics.csv"))]
    done.sort(key=lambda d: os.path.getmtime(os.path.join(d, "final", "metrics.csv")))
    if len(done) < 2:
        die("need two finished runs under asic/runs/")
    return done[-2], done[-1]


def flop_q_names(run):
    """map flip-flop instance -> name of the register it implements (its Q net).

    Read from the netlist straight out of synthesis: placement and routing
    keep the instance names but often rename the Q net (netNNN) when they
    insert buffers, so the final netlist is only a fallback."""
    m = {}
    for pat in (os.path.join("*-yosys-synthesis", "*.nl.v"), os.path.join("final", "nl", "*.nl.v")):
        for nl in glob.glob(os.path.join(run, pat)):
            for k, v in _flops(nl).items():
                if k not in m or re.match(r"net\d+$", m[k]):
                    m[k] = v
    return m


def _flops(nl):
    m, inst = {}, None
    for line in open(nl):
        a = re.match(r"\s*sky130_fd_sc_hd__\w*df\w*\s+(\S+)\s*\(", line)
        if a:
            inst = a.group(1)
            continue
        if inst:
            q = re.search(r"\.Q\((.+?)\s*\)", line)
            if q:
                m[inst] = q.group(1).lstrip("\\").strip()
                inst = None
            elif line.strip().endswith(");"):
                inst = None
    return m


def sta_dir(run):
    d = sorted(glob.glob(os.path.join(run, "*-openroad-stapostpnr")))
    return d[-1] if d else None


def parse_paths(run, corner, qnames):
    """[(slack, startpoint, endpoint-name)] from the corner's max.rpt"""
    d = sta_dir(run)
    if not d:
        return []
    f = os.path.join(d, corner, "max.rpt")
    if not os.path.isfile(f):
        return []
    out, sp, ep = [], None, None
    for line in open(f):
        if line.startswith("Startpoint:"):
            sp = line.split()[1]
        elif line.startswith("Endpoint:"):
            ep = line.split()[1]
            if "flip-flop" in line or "latch" in line:
                ep = qnames.get(ep, ep)
        elif line.rstrip().endswith("(VIOLATED)") or line.rstrip().endswith("(MET)"):
            if "slack" in line and sp and ep:
                out.append((float(line.split()[0]), sp, ep))
                sp = ep = None
    return out


def group_of(ep):
    for rx, g in GROUPS:
        if re.search(rx, ep):
            return g
    return "other registers"


def bits_of(name):
    return re.sub(r"\[\d+\]", "", name)


def load(run):
    metrics = {r[0]: r[1] for r in csv.reader(open(os.path.join(run, "final", "metrics.csv")))}
    cfg = json.load(open(os.path.join(run, "resolved.json")))
    qn = flop_q_names(run)
    paths = {c: parse_paths(run, c, qn) for c, _ in CORNERS}
    return dict(name=os.path.basename(run), metrics=metrics, cfg=cfg, paths=paths)


def f(m, key):
    try:
        return float(m[key])
    except (KeyError, ValueError):
        return None


def fmax(period, slack):
    return 1000.0 / (period - slack) if slack is not None else None


def fmt(v, unit="", nd=2, sign=False):
    if v is None:
        return "-"
    s = f"{v:+.{nd}f}" if sign else f"{v:,.{nd}f}"
    return s + unit


def table(title, head, rows, md):
    widths = [max(len(str(x)) for x in col) for col in zip(head, *rows)]
    if md:
        print(f"\n**{title}**\n")
        print("| " + " | ".join(head) + " |")
        print("|" + "|".join("---" for _ in head) + "|")
        for r in rows:
            print("| " + " | ".join(str(x) for x in r) + " |")
    else:
        print(f"\n{title}")
        line = "  ".join(f"{h:<{w}}" for h, w in zip(head, widths))
        print(line)
        print("-" * len(line))
        for r in rows:
            print("  ".join(f"{str(x):<{w}}" for x, w in zip(r, widths)))


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    md = "--md" in sys.argv
    if len(args) == 2:
        ra, rb = resolve(args[0]), resolve(args[1])
    elif not args:
        ra, rb = newest_two()
    else:
        die("give two runs (tags or paths), or none for the two newest")
    A, B = load(ra), load(rb)
    na, nb = A["name"], B["name"]

    def arch(r):
        d = r["cfg"].get("VERILOG_DEFINES") or []
        return ", ".join(d) if d else "(none)"

    table("Runs", ["", "A", "B"], [
        ["run", na, nb],
        ["VERILOG_DEFINES", arch(A), arch(B)],
        ["CLOCK_PERIOD", f'{A["cfg"]["CLOCK_PERIOD"]} ns', f'{B["cfg"]["CLOCK_PERIOD"]} ns'],
    ], md)

    pa, pb = float(A["cfg"]["CLOCK_PERIOD"]), float(B["cfg"]["CLOCK_PERIOD"])
    rows = []
    for c, desc in CORNERS:
        sa = f(A["metrics"], f"timing__setup__ws__corner:{c}")
        sb = f(B["metrics"], f"timing__setup__ws__corner:{c}")
        fa, fb = fmax(pa, sa), fmax(pb, sb)
        d = (fb - fa) if fa and fb else None
        rows.append([f"{c} ({desc})", fmt(sa, " ns", sign=True), fmt(sb, " ns", sign=True),
                     fmt(fa, " MHz", 1), fmt(fb, " MHz", 1), fmt(d, " MHz", 2, sign=True)])
    table("Setup slack and Fmax ~ 1/(period - slack)  [the flow optimises and checks only nom_tt]",
          ["corner", "A slack", "B slack", "A Fmax", "B Fmax", "B - A"], rows, md)

    rows = []
    for c, _ in CORNERS:
        for tag, R in (("A", A), ("B", B)):
            p = R["paths"][c]
            if p:
                s, sp, ep = min(p)
                rows.append([c, tag, sp, ep, fmt(s, " ns", sign=True)])
    table("Worst path per corner", ["corner", "run", "start", "end", "slack"], rows, md)

    for c in ("nom_tt_025C_1v80", SIGNOFF):
        ga, gb = {}, {}
        for R, g in ((A, ga), (B, gb)):
            for s, sp, ep in R["paths"][c]:
                k = group_of(ep)
                if k not in g or s < g[k][0]:
                    g[k] = (s, bits_of(ep))
        cut_a = max((s for s, _, _ in A["paths"][c]), default=None)
        cut_b = max((s for s, _, _ in B["paths"][c]), default=None)
        keys = sorted(set(ga) | set(gb),
                      key=lambda k: min(ga.get(k, (99,))[0], gb.get(k, (99,))[0]))
        rows = []
        for k in keys:
            a = ga.get(k)
            b = gb.get(k)
            sa = fmt(a[0], " ns", sign=True) if a else f"> {cut_a:+.2f} ns"
            sb = fmt(b[0], " ns", sign=True) if b else f"> {cut_b:+.2f} ns"
            d = fmt(b[0] - a[0], " ns", sign=True) if a and b else "-"
            ex = (b or a)[1]
            rows.append([k, sa, sb, d, ex])
        table(f"Worst setup slack per destination, {c}  (from the 1000 worst endpoints; "
              f"'> x' = not among them)",
              ["destination", "A", "B", "B - A", "example endpoint"], rows, md)

    def m(R, key, scale=1.0, nd=0):
        v = f(R["metrics"], key)
        return fmt(v * scale if v is not None else None, "", nd)

    rows = []
    for label, key, scale, nd in (
        ("std cells (logic)", "design__instance__count__stdcell", 1, 0),
        ("  flip-flops", "design__instance__count__class:sequential_cell", 1, 0),
        ("  timing-repair buffers", "design__instance__count__class:timing_repair_buffer", 1, 0),
        ("  hold buffers", "design__instance__count__hold_buffer", 1, 0),
        ("cell area (mm²)", "design__instance__area__stdcell", 1e-6, 4),
        ("die area (mm²)", "design__die__area", 1e-6, 4),
        ("power (mW)", "power__total", 1e3, 2),
        ("max-slew violations", "design__max_slew_violation__count", 1, 0),
        ("max-cap violations", "design__max_cap_violation__count", 1, 0),
        ("route DRC errors", "route__drc_errors", 1, 0),
        ("LVS errors", "design__lvs_error__count", 1, 0),
        ("antenna violating nets", "antenna__violating__nets", 1, 0),
    ):
        va, vb = f(A["metrics"], key), f(B["metrics"], key)
        d = fmt((vb - va) * scale, "", nd, sign=True) if va is not None and vb is not None else "-"
        rows.append([label, m(A, key, scale, nd), m(B, key, scale, nd), d])
    table("Size, power, checks", ["", "A", "B", "B - A"], rows, md)


if __name__ == "__main__":
    main()
