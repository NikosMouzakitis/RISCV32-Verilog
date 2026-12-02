# Disassembly of prog.elf
# PC is tb_soc.dut.cpu.pc; word = dut.ram[] index (pc>>2)
#
#   PC       word   instr     assembly
#   -------- ------ --------  -----------------------------

00000000 <_start>:
    00000000      0 00001117  auipc sp,0x1
    00000004      1 18010113  addi sp,sp,384 # 1180 <_stack_top>
    00000008      2 17b00293  li t0,379
    0000000c      3 17b00313  li t1,379

00000010 <zero_bss>:
    00000010      4 0062d863  bge t0,t1,20 <done_bss>
    00000014      5 0002a023  sw zero,0(t0)
    00000018      6 00428293  addi t0,t0,4
    0000001c      7 ff5ff06f  j 10 <zero_bss>

00000020 <done_bss>:
    00000020      8 108000ef  jal 128 <main>
    00000024      9 100002b7  lui t0,0x10000
    00000028     10 00428293  addi t0,t0,4 # 10000004 <_stack_top+0xfffee84>
    0000002c     11 0002a023  sw zero,0(t0)
    00000030     12 0000006f  j 30 <done_bss+0x10>

00000034 <putchar_>:
    00000034     13 100007b7  lui a5,0x10000
    00000038     14 00a78023  sb a0,0(a5) # 10000000 <_stack_top+0xfffee80>
    0000003c     15 00008067  ret

00000040 <print>:
    00000040     16 00054783  lbu a5,0(a0)
    00000044     17 00078c63  beqz a5,5c <print+0x1c>
    00000048     18 10000737  lui a4,0x10000
    0000004c     19 00150513  addi a0,a0,1
    00000050     20 00f70023  sb a5,0(a4) # 10000000 <_stack_top+0xfffee80>
    00000054     21 00054783  lbu a5,0(a0)
    00000058     22 fe079ae3  bnez a5,4c <print+0xc>
    0000005c     23 00008067  ret

00000060 <sum_to>:
    00000060     24 02a05063  blez a0,80 <sum_to+0x20>
    00000064     25 00150713  addi a4,a0,1
    00000068     26 00100793  li a5,1
    0000006c     27 00000513  li a0,0
    00000070     28 00f50533  add a0,a0,a5
    00000074     29 00178793  addi a5,a5,1
    00000078     30 fee79ce3  bne a5,a4,70 <sum_to+0x10>
    0000007c     31 00008067  ret
    00000080     32 00000513  li a0,0
    00000084     33 00008067  ret

00000088 <print_int>:
    00000088     34 00050e63  beqz a0,a4 <print_int+0x1c>
    0000008c     35 00000693  li a3,0
    00000090     36 00900713  li a4,9
    00000094     37 00a05663  blez a0,a0 <print_int+0x18>
    00000098     38 ff010113  addi sp,sp,-16
    0000009c     39 0440006f  j e0 <print_int+0x58>
    000000a0     40 00008067  ret
    000000a4     41 100007b7  lui a5,0x10000
    000000a8     42 03000713  li a4,48
    000000ac     43 00e78023  sb a4,0(a5) # 10000000 <_stack_top+0xfffee80>
    000000b0     44 00008067  ret
    000000b4     45 00000793  li a5,0
    000000b8     46 ff650513  addi a0,a0,-10
    000000bc     47 00178793  addi a5,a5,1
    000000c0     48 fea74ce3  blt a4,a0,b8 <print_int+0x30>
    000000c4     49 00168693  addi a3,a3,1
    000000c8     50 00410613  addi a2,sp,4
    000000cc     51 00d60633  add a2,a2,a3
    000000d0     52 03050513  addi a0,a0,48
    000000d4     53 fea60fa3  sb a0,-1(a2)
    000000d8     54 04f05463  blez a5,120 <print_int+0x98>
    000000dc     55 00078513  mv a0,a5
    000000e0     56 fca74ae3  blt a4,a0,b4 <print_int+0x2c>
    000000e4     57 00168793  addi a5,a3,1
    000000e8     58 01068713  addi a4,a3,16
    000000ec     59 002706b3  add a3,a4,sp
    000000f0     60 03050513  addi a0,a0,48
    000000f4     61 fea68a23  sb a0,-12(a3)
    000000f8     62 02f05063  blez a5,118 <print_int+0x90>
    000000fc     63 00410693  addi a3,sp,4
    00000100     64 00f687b3  add a5,a3,a5
    00000104     65 10000637  lui a2,0x10000
    00000108     66 fff7c703  lbu a4,-1(a5)
    0000010c     67 00e60023  sb a4,0(a2) # 10000000 <_stack_top+0xfffee80>
    00000110     68 fff78793  addi a5,a5,-1
    00000114     69 fef69ae3  bne a3,a5,108 <print_int+0x80>
    00000118     70 01010113  addi sp,sp,16
    0000011c     71 00008067  ret
    00000120     72 00068793  mv a5,a3
    00000124     73 fd5ff06f  j f8 <print_int+0x70>

00000128 <main>:
    00000128     74 ff010113  addi sp,sp,-16
    0000012c     75 00112623  sw ra,12(sp)
    00000130     76 15c00513  li a0,348
    00000134     77 f0dff0ef  jal 40 <print>
    00000138     78 17000513  li a0,368
    0000013c     79 f05ff0ef  jal 40 <print>
    00000140     80 100007b7  lui a5,0x10000
    00000144     81 00a00713  li a4,10
    00000148     82 00e78023  sb a4,0(a5) # 10000000 <_stack_top+0xfffee80>
    0000014c     83 00000513  li a0,0
    00000150     84 00c12083  lw ra,12(sp)
    00000154     85 01010113  addi sp,sp,16
    00000158     86 00008067  ret

# ---- data sections (raw bytes) ----
Contents of section .rodata:
 015c 48656c6c 6f206672 6f6d2052 56333249  Hello from RV32I
 016c 210a0000 74657374 20707269 6e7400    !...test print. 
