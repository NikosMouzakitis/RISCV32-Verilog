# mul_test.s — bare-metal multiplication test for riscv_core (no SoC, no C runtime).
#
# Runs on tb_core_asm.v: instructions are fetched from a hex image at address 0,
# results are stored to dmem so they also show up on the dmem_* bus in the VCD,
# and EBREAK halts the core (sets `halted`).
#
# Expected register values at the end:
#   x10 a0 = 23
#   x11 a1 = 4            (0xffffffd3)
#   x12 a2 = a0*a1 = -5535  (0xffffea61)   mul    (low 32 bits)
#   x13 a3 = -1             (0xffffffff)   mulh   (signed high bits of -5535)
#   x14 a4 = 0x12345678
#   x15 a5 = 0x9abcdef0
#   x16 a6 = 0x242d2080     mul    a4*a5 low word
#   x17 a7 = 0xf8cc93d6     mulh   a4*a5 high word, signed x signed
#   x28 t3 = 0x0b00ea4e     mulhu  a4*a5 high word, unsigned x unsigned
#   x29 t4 = 0x0b00ea4e     mulhsu a4*a5 high word, signed x unsigned (a4 > 0)
#   dmem[0..2] = a2, a6, a7

    .section .text.init
    .globl _start
_start:
    # --- small signed case -------------------------------------------------
    li    a0,23 
    li    a1, 4
    mul   a2, a0, a1          # low 32 bits of 123 * -45
    mulh  a3, a0, a1          # high 32 bits (sign extension -> -1)

    # --- 32x32 -> 64 case: exercises the high-word variants ---------------
    li    a4, 0xc
    li    a5, 0x3
    mul    a6, a4, a5
    mulh   a7, a4, a5
    mulhu  t3, a4, a5
    mulhsu t4, a4, a5

    # --- write results to data memory (visible on dmem_we/addr/wdata) -----
    sw    a2, 0(zero)
    sw    a6, 4(zero)
    sw    a7, 8(zero)

    ebreak                    # halt: core raises `halted`
1:  j 1b
