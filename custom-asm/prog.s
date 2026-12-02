# prog.s — your custom assembly program. Run it with:  make custom
#
# Runs on the bare core (custom-asm/tb_custom.v): code starts at address 0,
# data memory is 256 words at address 0, and EBREAK ends the simulation.
# At the end the testbench prints every register and the used data memory.

    .section .text.init
    .globl _start
_start:
    # example: sum 1..10 into a0, store it to dmem[0]
    li    a0, 0              # sum
    li    t0, 1              # i
    li    t1, 10             # limit
loop:
    add   a0, a0, t0
    addi  t0, t0, 1
    ble   t0, t1, loop

    sw    a0, 0(zero)        # dmem[0] = 55 (0x37)

    ebreak                   # halt
1:  j 1b
