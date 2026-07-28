# crt0.s — startup code. Runs first, sets up the stack, calls main, then halts.
    .section .text.init
    .globl _start
_start:
    # set the stack pointer to the top of RAM (defined in linker script)
    la   sp, _stack_top

    # zero the .bss section
    la   t0, _bss_start
    la   t1, _bss_end
zero_bss:
    bge  t0, t1, done_bss
    sw   zero, 0(t0)
    addi t0, t0, 4
    j    zero_bss
done_bss:

    call main            # run the program

    # main returned: halt by writing to the halt MMIO address (0x10000004)
    li   t0, 0x10000004
    sw   zero, 0(t0)
1:  j 1b                 # spin forever (shouldn't reach)
