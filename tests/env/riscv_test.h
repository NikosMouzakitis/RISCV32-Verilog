// tests/env/riscv_test.h — minimal test environment for our RV32IM core.
//
// Stands in for upstream riscv-tests' env/p/riscv_test.h, which assumes a
// full machine (U/S modes, PMP, satp, trap vectors). Our core has none of
// that, so this env does the bare minimum:
//
//   * code starts at _start (address 0, via .text.init and link.ld)
//   * result is reported by a store to the SoC's halt/tohost MMIO address,
//     using the standard tohost encoding:
//         1                   -> PASS
//         (TESTNUM << 1) | 1  -> FAIL in sub-test TESTNUM
//     The testbench (tests/tb_isa.v) decodes this value.

#ifndef _ENV_RV32_SIM_H
#define _ENV_RV32_SIM_H

#define TOHOST_ADDR 0x10000004

#define RVTEST_RV32U .macro init; .endm
#define RVTEST_RV64U RVTEST_RV32U

// Register holding the current sub-test number (set by TEST_CASE).
#define TESTNUM gp

#define RVTEST_CODE_BEGIN       \
        .section .text.init;    \
        .align  6;              \
        .globl _start;          \
_start:                         \
        init;

#define RVTEST_CODE_END         \
        unimp

#define RVTEST_PASS             \
        fence;                  \
        li   TESTNUM, 1;        \
        li   t0, TOHOST_ADDR;   \
        sw   TESTNUM, 0(t0);    \
1:      j    1b;

#define RVTEST_FAIL             \
        fence;                  \
1:      beqz TESTNUM, 1b;       \
        sll  TESTNUM, TESTNUM, 1; \
        or   TESTNUM, TESTNUM, 1; \
        li   t0, TOHOST_ADDR;   \
        sw   TESTNUM, 0(t0);    \
2:      j    2b;

#define EXTRA_DATA

#define RVTEST_DATA_BEGIN       \
        EXTRA_DATA              \
        .data;                  \
        .align 4;

#define RVTEST_DATA_END

#endif
