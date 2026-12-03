# docs

## Single-cycle datapath

![single-cycle datapath](single_cycle_datapath.svg)

`single_cycle_datapath.svg` is generated from `draw_datapath.py`, so it stays
in sync when the core changes:

    python3 docs/draw_datapath.py

Conventions: black = data, blue dashed = control from the decoder, red = the
store critical path found by LibreLane STA (sky130), gray = memories that
live in `soc.v` (outside `riscv_core`). A short wire ending in a dashed
*name tag* connects to the tag with the same name, as textbook figures do to
avoid long wires.

### The red path

register file read (`rs1`) → ALU → `alu_result[1:0]` → LSU byte-lane shift
→ `dmem_wdata`. The ALU's low result bits are slow for a store even though
a store only needs an ADD, because `result[0]` is also wired through the
`slt`/`sltu` comparators (full 32-bit carry chain) and the shifter, plus the
operation-select mux. The planned AGU (a dedicated `rs1 + imm` adder for
memory addresses) takes the store off this path; see the AGU section below.

## Baseline: single-cycle core in sky130 (before AGU)

LibreLane 3.0.17, `sky130A` / `sky130_fd_sc_hd`, `riscv_core` only (memories
outside), `CLOCK_PERIOD` = 25 ns, default I/O budget of 5 ns (20 % of the
period) for the external memories. Run `RUN_2026-12-02_20-57-18`.

Fmax ≈ 1 / (period − slack). Setup slack after routing, per corner:

| corner | meaning | setup slack | ≈ Fmax |
|---|---|---|---|
| `nom_ff_n40C_1v95` | fast silicon, cold, high V | +8.19 ns | 59 MHz |
| `nom_tt_025C_1v80` | typical silicon, 25 °C, 1.8 V | +4.55 ns | **49 MHz** |
| `nom_ss_100C_1v60` | slow silicon, hot, low V (sign-off) | −4.90 ns | **33 MHz** |
| `max_ss_100C_1v60` | as above, worst-case wires | −5.85 ns | 32 MHz |

Worst paths, both starting at `imem_rdata[18]` (the instruction's `rs1`
field coming from instruction memory):

- typical corner: register-file read → ALU → LSU lane shift →
  `dmem_wdata[22]` (the red path in the figure)
- slow corner: register-file read → ALU → writeback mux → back into the
  register file (`rf.regs[20][26]`), i.e. an ordinary `add`/`slt`-type
  instruction, not a store

| | |
|---|---|
| standard cells (logic, no fill/tap) | 16,428 (1,680 flip-flops) |
| cell area | 0.153 mm² (of which 0.033 mm² timing-repair buffers) |
| die area | 0.239 mm² |
| power (default activity, 40 MHz) | ≈ 9 mW |
| DRC / LVS / antenna | clean / clean / pass |
| max-slew violations (slow corner) | 4,212 |

Notes: the Fmax formula is approximate because the 5 ns I/O budget scales
with the period; a sweep of `CLOCK_PERIOD` gives the real limit. The slow
corner is the one a real chip must meet.

## After: single-cycle core with AGU

![single-cycle datapath with AGU](single_cycle_agu_datapath.svg)

    python3 docs/draw_datapath.py --agu      # -> single_cycle_agu_datapath.svg

`agu.v` is a dedicated `rs1 + imm` adder. Its output `agu_addr` drives
`dmem_addr`, the LSU's byte-lane select (`addr[1:0]`) and the jalr target
(it replaces the old jalr adder, so it costs almost no area). The ALU result
now only goes to the writeback mux. `make isa`: 49/49, waveforms identical
(the change is purely in timing). Same flow and config, run
`RUN_2026-12-03_09-07-00`.

| corner | before: slack | after: slack | before ≈ Fmax | after ≈ Fmax |
|---|---|---|---|---|
| `nom_ff_n40C_1v95` | +8.19 ns | +8.21 ns | 59.6 MHz | 59.7 MHz |
| `nom_tt_025C_1v80` | +4.55 ns | +4.69 ns | 48.9 MHz | 49.2 MHz |
| `nom_ss_100C_1v60` (sign-off) | −4.90 ns | −4.56 ns | 33.5 MHz | 33.8 MHz |
| `max_ss_100C_1v60` | −5.85 ns | −5.38 ns | 32.6 MHz | 33.1 MHz |

| | before | after |
|---|---|---|
| standard cells | 16,428 | 16,279 |
| cell area | 0.1532 mm² | 0.1519 mm² |
| power | 8.99 mW | 9.32 mW |
| hold-fix buffers | 656 | 1,279 |
| DRC / LVS / antenna | clean | clean |

New worst paths:

- typical corner: `imem_rdata[18]` → register-file read → **AGU adder** →
  `dmem_addr[30]` (the red path in the figure). The store path through the
  ALU is gone.
- slow corner: `imem_rdata[23]` (the `rs2` field) → register-file read →
  ALU → writeback mux → `rf.regs[14][31]`. Same kind of path as before.

### Why Fmax barely moved

The AGU fixed the path it was aimed at: the store path is no longer the
worst, and mid-flow STA showed the typical-corner slack going from +2.6 to
+4.8 ns. But Fmax is set by the **slow** corner, and there the worst path
was never the store. It is the register-to-register loop of an ordinary ALU
instruction: read a register, compute, write the result back into the
register file, all in one cycle. The AGU does not touch that loop, so the
sign-off Fmax only improves by noise-level amounts (~0.3 MHz).

The lesson: optimise the path that limits the *sign-off* corner. For a
single-cycle core that is register file → ALU → register file, and the real
fix for it is pipelining (an ID/EX register cuts it in two). The AGU still
helps in a pipeline: it lets the memory address be ready earlier in its stage.
