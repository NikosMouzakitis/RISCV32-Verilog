# Single-Cycle RV32IM Core

A single-cycle RISC-V core implementing **RV32IM + Zicsr** with machine-mode
traps and a multi-cycle multiply/divide unit (with stall mechanism).

## Modules

| File            | Purpose |
|-----------------|---------|
| `riscv_core.v`  | Top-level core: fetch, decode, control, PC mux, stall logic |
| `regfile.v`     | 32x32 register file, x0 hardwired to zero |
| `alu.v`         | Arithmetic/logic unit (add/sub/and/or/xor/shift/slt) |
| `alu_control.v` | Decodes funct3/funct7 into ALU operation |
| `imm_gen.v`     | Immediate generation for I/S/B/U/J formats |
| `branch_unit.v` | Branch condition evaluation (beq/bne/blt/bge/bltu/bgeu) |
| `lsu.v`         | Load/store unit: byte-enables, sign/zero extension |
| `dmem.v`        | Data memory (byte-addressable) |
| `csr.v`         | Control/status registers + trap state saving |
| `muldiv.v`      | Multi-cycle multiply/divide (M extension), start/busy/done |
| `soc.v`         | Ties core to unified memory + memory-mapped I/O |

## Instruction support

- **RV32I**: all arithmetic, logic, loads, stores, branches, jumps, lui/auipc
- **Zicsr**: csrrw/csrrs/csrrc (+ immediate forms)
- **System**: ecall, ebreak, mret + machine-mode trap handling
- **M extension**: mul, mulh, mulhu, mulhsu, div, divu, rem, remu

## Quick start

```bash
# run the built-in hand-assembled test
make

# run a C program (default hello.c)
make run
make run C=myprogram.c

# run all unit tests
make tests

# generate a schematic (needs yosys + netlistsvg)
make viz
```

## Toolchain requirements

- `iverilog` + `gtkwave` (simulation + waveforms)
- `riscv64-unknown-elf-gcc` (compiling C)
- `python3` (bin2hex.py)
- `yosys` + `netlistsvg` (optional, for schematics)

## Notes / known limitations

- **Single-cycle with async memory** — for FPGA (e.g. PolarFire Icicle Kit)
  the memory must be adapted to synchronous block RAM.
- Divide-by-zero does not yet follow the RISC-V spec's defined results.
- No interrupt handling (mie/mip present but not wired to real sources).
- Compile C with `-march=rv32im` to use the hardware mul/div.
  Note: constant expressions like `14/3` get folded by the compiler and
  will NOT exercise the divider; use runtime (e.g. volatile) operands.
