#!/usr/bin/env python3
# disasm.py — disassemble the program the SoC runs, for reading next to the waves.
#
# Usage:
#   python3 disasm.py                   # prog.elf -> prog.asm + prog.pcfilter
#   python3 disasm.py foo.elf out.asm   # custom input/output
#
# Writes two files:
#   prog.asm       Full disassembly. Each line starts with the PC in hex (as it
#                  shows up on tb_soc.dut.cpu.pc in GTKWave) and the RAM word
#                  index (pc/4, i.e. dut.ram[] index), then the raw instruction
#                  word (matches dut.cpu instr / prog.hex) and the assembly.
#   prog.pcfilter  GTKWave translate filter: maps each PC value to its
#                  instruction text. In GTKWave select tb_soc.dut.cpu.pc,
#                  right-click > Data Format > Translate Filter File > Enable
#                  and Select > load prog.pcfilter. The PC trace then reads
#                  "0000002c sw zero,0(t0)" instead of a bare hex number.

import re
import subprocess
import sys

OBJDUMP = "riscv64-unknown-elf-objdump"

# "      2c:\t0002a023          \tsw\tzero,0(t0)"
INSN_RE = re.compile(r"^\s*([0-9a-f]+):\s+([0-9a-f]{8}|[0-9a-f]{4})\s+(.*)$")
# "00000034 <putchar_>:"
LABEL_RE = re.compile(r"^([0-9a-f]+) <(.+)>:$")


def main():
    elf = sys.argv[1] if len(sys.argv) > 1 else "prog.elf"
    out = sys.argv[2] if len(sys.argv) > 2 else elf.rsplit(".", 1)[0] + ".asm"
    filt = out.rsplit(".", 1)[0] + ".pcfilter"

    # -d: code sections only; -z: keep zero blocks so addresses stay contiguous.
    # Data (.rodata/.data) is dumped separately below as raw words.
    dis = subprocess.run([OBJDUMP, "-d", "-z", elf],
                         capture_output=True, text=True, check=True).stdout
    data = subprocess.run([OBJDUMP, "-s", "-j", ".rodata", "-j", ".data", elf],
                          capture_output=True, text=True).stdout

    lines = []
    pcmap = {}   # pc -> "label+off: insn" for the GTKWave filter
    label = None
    lines.append("# Disassembly of %s" % elf)
    lines.append("# PC is tb_soc.dut.cpu.pc; word = dut.ram[] index (pc>>2)")
    lines.append("#")
    lines.append("#   PC       word   instr     assembly")
    lines.append("#   -------- ------ --------  -----------------------------")

    for raw in dis.splitlines():
        m = LABEL_RE.match(raw)
        if m:
            label = m.group(2)
            lines.append("")
            lines.append("%s <%s>:" % (m.group(1), label))
            continue
        m = INSN_RE.match(raw)
        if not m:
            continue
        pc = int(m.group(1), 16)
        word = m.group(2)
        asm = re.sub(r"\s+", " ", m.group(3).replace("\t", " ")).strip()
        lines.append("    %08x %6d %s  %s" % (pc, pc >> 2, word, asm))
        # filter text: drop the trailing "# comment" objdump adds
        short = asm.split(" #")[0]
        pcmap[pc] = "%08x %s: %s" % (pc, label or "?", short)

    if data.strip():
        lines.append("")
        lines.append("# ---- data sections (raw bytes) ----")
        for raw in data.splitlines():
            if raw.strip() and not raw.startswith(elf) and "file format" not in raw:
                lines.append(raw)

    with open(out, "w") as f:
        f.write("\n".join(lines) + "\n")

    # GTKWave translate filter: "<hex value> <text>" per line. Values must
    # match the signal width (32-bit pc -> 8 hex digits).
    with open(filt, "w") as f:
        for pc in sorted(pcmap):
            f.write("%08x %s\n" % (pc, pcmap[pc]))

    print("wrote %s (%d instructions) and %s" % (out, len(pcmap), filt))


if __name__ == "__main__":
    main()
