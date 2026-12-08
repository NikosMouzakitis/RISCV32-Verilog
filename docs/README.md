# docs

- [single-cycle → 5-stage pipeline (Ελληνικά)](pipeline.md): `riscv_pipe.v`, τι άλλαξε και γιατί, με πλήρες σχηματικό (`pipeline_datapath.svg`)
- Full schematics, every RTL signal by name (for printing; regenerate with the scripts):
  [single-cycle `riscv_core.v`](single_cycle_full.svg) (`python3 docs/draw_single_cycle.py`),
  [pipeline `riscv_pipe.v`](pipeline_datapath.svg) (`python3 docs/draw_pipeline.py`).
  Both scripts share the helpers in `schem.py` and check that no signal is missing.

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
| `nom_ss_100C_1v60` | slow silicon, hot, low V | −4.90 ns | **33 MHz** |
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
| `nom_ss_100C_1v60` (slow) | −4.90 ns | −4.56 ns | 33.5 MHz | 33.8 MHz |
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

## Correction: which corner the flow optimises, and the real Fmax

The sections above treat `nom_ss` as the sign-off corner. That is wrong for
this flow. `asic/runs/*/resolved.json` shows `DEFAULT_CORNER = nom_tt_025C_1v80`
and `TIMING_VIOLATION_CORNERS = ['*tt*']`. LibreLane repairs and checks
timing **only at the typical corner**. The slow-corner numbers are reported,
but nothing optimises for them.

There is a second problem with the 25 ns runs. Timing repair only works on
paths that miss the period, and at 25 ns almost nothing missed at `nom_tt`.
Those runs therefore show un-optimised logic, not the real Fmax. To measure
Fmax, give a tight period so the tool has to work: `make asic PERIOD=<ns>`.

Results with tight clocks (both meet timing at `nom_tt`, so these are lower
bounds):

| | single-cycle + AGU (`sc_p17`, 17 ns) | pipeline (`pipe_p12`, 12 ns) |
|---|---|---|
| typical (`nom_tt`) | +1.12 ns → **63.0 MHz** | +1.29 ns → **93.4 MHz** |
| slow (`nom_ss`, not optimised) | 42.4 MHz | 52.3 MHz |
| fast (`nom_ff`) | 78.2 MHz | 126.9 MHz |
| worst `nom_tt` path | `imem_rdata` → `dmem_addr` (through the core) | `reset` → `md.mul_acc` (muldiv) |
| cell area / power | 0.153 mm² / 13.8 mW | 0.173 mm² / 18.6 mW |

With 7 % more cycles (riscv-tests), the pipeline runs programs about
**1.39× faster** at the typical corner (93.4 / 63.0 / 1.07). It costs 13 %
more cell area and 35 % more power.

Compare with the 25 ns runs (49.2 and 68.2 MHz): a tight period alone gives
+28 % (single-cycle) and +37 % (pipeline) Fmax, from the same RTL.

A second, tighter round finds the ceiling: both runs miss `nom_tt` by a
little, so Fmax ≈ 1/(period − slack) is the best the flow reaches.

| | single-cycle + AGU (`sc_p15`, 15 ns) | pipeline (`pipe_p10`, 10 ns) |
|---|---|---|
| typical (`nom_tt`) | −0.25 ns → **65.6 MHz** | −0.33 ns → **96.8 MHz** |
| worst `nom_tt` path | `imem_rdata` → `dmem_addr` | `muldiv` multiplier (`md.mul_acc`) |
| power | 15.6 mW | 22.3 mW |

Pipeline speed-up on programs: 96.8 / 65.6 / 1.07 ≈ **1.38×**. The pipeline
is now limited by the 32-bit add inside the multi-cycle multiplier, not by
the pipeline itself.
