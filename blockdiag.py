#!/usr/bin/env python3
"""blockdiag.py - architectural block diagram from a Yosys JSON netlist.

Unlike `yosys show` / netlistsvg (which draw the *gate-level* netlist), this
draws the *hierarchy*: one box per module instance, one labelled edge per wire
between them. That is the "blocks and connections" view.

Usage:
    yosys -p "read_verilog -sv *.v; hierarchy -top soc; proc; write_json h.json"
    python3 blockdiag.py h.json soc | dot -Tsvg -o soc_arch.svg
"""
import json
import sys
from collections import defaultdict

CONST = {"0", "1", "x", "z"}


def port_dirs(design, modname):
    """Port name -> 'input'/'output' for a module definition."""
    mod = design["modules"].get(modname)
    if not mod:
        return {}
    return {p: v["direction"] for p, v in mod.get("ports", {}).items()}


def build(design, top):
    mod = design["modules"][top]

    # candidate named nets (skip yosys-generated names)
    nets = {name: net["bits"] for name, net in mod.get("netnames", {}).items()
            if not net.get("hide_name")}

    bit2names = defaultdict(set)
    for name, bits in nets.items():
        for b in bits:
            if b not in CONST:
                bit2names[b].add(name)

    def netof(bits):
        """Pick the net name that best explains this port's bits.

        Nets can overlap (csr_addr is a slice of instr), so alphabetical order
        picks the wrong one. Score instead: an exact bit-for-bit match wins,
        then the net covering the most of the port's bits, then the narrowest.
        """
        key = [b for b in bits if b not in CONST]
        if not key:
            return None
        cands = set()
        for b in key:
            cands |= bit2names.get(b, set())
        if not cands:
            return None
        want = set(key)

        def score(name):
            nb = nets[name]
            return (nb == list(bits),           # exact match, same order
                    len(want & set(nb)),        # coverage of the port
                    -len(nb),                   # prefer the tighter net
                    name)
        return max(cands, key=score)

    # only real module instances become blocks; $-cells are glue logic
    insts = {n: c for n, c in mod.get("cells", {}).items()
             if not c["type"].startswith("$")}

    # Match producers to consumers by the BITS they share, not by net name.
    # Slices and continuous assigns (funct3 = instr[14:12]) mean one physical
    # signal has several names, so name matching drops real connections.
    drivers = []   # (inst, port, set(bits))
    sinks = []     # (inst, port, set(bits))
    used = defaultdict(set)

    def realbits(bits):
        return {b for b in bits if b not in CONST}

    for iname, cell in insts.items():
        dirs = port_dirs(design, cell["type"])
        for port, bits in cell["connections"].items():
            rb = realbits(bits)
            if not rb:
                continue
            used[iname].add(port)
            (drivers if dirs.get(port) == "output" else sinks).append(
                (iname, port, rb, bits))

    # top-level ports drive/consume too (direction is from *inside* the module)
    topports = {}
    for pname, p in mod.get("ports", {}).items():
        rb = realbits(p["bits"])
        topports[pname] = (p["direction"], len(p["bits"]))
        entry = (f"__port_{pname}", pname, rb, p["bits"])
        (drivers if p["direction"] == "input" else sinks).append(entry)

    return insts, drivers, sinks, used, topports, netof


def emit(design, top):
    insts, drivers, sinks, used, topports, netof = build(design, top)
    o = []
    w = o.append
    w(f'digraph "{top}" {{')
    w('  rankdir=LR;  splines=spline;  nodesep=0.45;  ranksep=2.0;  concentrate=false;')
    w('  graph [bgcolor=white, fontname="Helvetica", label="' + top +
      ' - block diagram", labelloc=t, fontsize=20];')
    w('  node  [fontname="Helvetica", fontsize=11];')
    w('  edge  [fontname="Helvetica", fontsize=9, color="#555555"];')

    # ---- top-level I/O ----
    for pname, (d, n) in sorted(topports.items()):
        shape = "invhouse" if d == "input" else "house"
        color = "#1f6feb" if d == "input" else "#b34700"
        lbl = pname + (f"[{n-1}:0]" if n > 1 else "")
        w(f'  "__port_{pname}" [shape={shape}, style=filled, fillcolor="#f0f4f8", '
          f'color="{color}", label="{lbl}"];')

    # ---- instance blocks (record: inputs left, outputs right) ----
    for iname, cell in sorted(insts.items()):
        dirs = port_dirs(design, cell["type"])
        ins = sorted(p for p in used[iname] if dirs.get(p) != "output")
        outs = sorted(p for p in used[iname] if dirs.get(p) == "output")
        li = "|".join(f"<i_{p}> {p}" for p in ins) or " "
        lo = "|".join(f"<o_{p}> {p}" for p in outs) or " "
        w(f'  "{iname}" [shape=record, style=filled, fillcolor="#fffbe6", '
          f'color="#8a6d1f", penwidth=1.6, '
          f'label="{{{{{li}}}|{iname} : {cell["type"]}|{{{lo}}}}}"];')

    # ---- edges: one per (driver port -> sink port) pair sharing any bits ----
    for (si, sp, sb, sraw) in drivers:
        for (di, dp, db, draw) in sinks:
            if si == di:
                continue
            shared = sb & db
            if not shared:
                continue
            # name the edge after the slice actually carried between the two
            carried = [b for b in draw if b in shared]
            lbl = netof(carried) or netof(list(shared)) or "?"
            n = len(carried)
            if n > 1:
                lbl += f"[{n-1}:0]"
            tail = f'"{si}":o_{sp}' if not si.startswith("__port_") else f'"{si}"'
            head = f'"{di}":i_{dp}' if not di.startswith("__port_") else f'"{di}"'
            bold = ", penwidth=2.0" if n > 1 else ""
            w(f'  {tail} -> {head} [label="{lbl}"{bold}];')
    w("}")
    return "\n".join(o)


if __name__ == "__main__":
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    design = json.load(open(sys.argv[1]))
    print(emit(design, sys.argv[2]))
