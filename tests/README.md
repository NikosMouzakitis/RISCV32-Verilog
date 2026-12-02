# ISA compliance tests

Official RISC-V tests from https://github.com/riscv-software-src/riscv-tests
(commit in `riscv-tests/UPSTREAM_COMMIT`, BSD license in `riscv-tests/LICENSE`),
vendored so the repo builds offline. Only the `rv32ui`/`rv32um` sources (and
the `rv64*` files they `#include`) plus `test_macros.h` are kept.

    make isa                    # build + run all 49, summary at the end
    make isa-one T=rv32um/div   # one test, with waves in tests/build/rv32um/div.vcd

## How it works

* `env/riscv_test.h` replaces upstream's `env/p/riscv_test.h` (which needs
  privilege modes/PMP/satp). It starts at `_start` = 0 and reports by storing
  to the SoC halt address `0x10000004`: `1` = pass, `(N<<1)|1` = failed sub-test N.
* `soc.v` latches that store in `tohost`; `tb_isa.v` decodes it and prints
  `PASS` / `FAIL ... sub-test N` / `TIMEOUT`.
* Sub-test N is the first argument of the `TEST_*` macro in the `.S` source,
  e.g. `TEST_RR_OP( 8, div, -1, -1<<63, 0 )`. Look in `tests/build/<test>.lst`
  for the disassembly.

`ma_data` (misaligned accesses) is skipped: the core neither supports nor
traps on them.
