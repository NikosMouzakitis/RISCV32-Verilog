# Makefile — build and run the RV32IM core.

# --- source lists ---
CORE = riscv_core.v regfile.v alu.v alu_control.v imm_gen.v lsu.v \
       dmem.v branch_unit.v csr.v muldiv.v
SOC  = soc.v $(CORE)

TOOL = riscv64-unknown-elf
CFLAGS = -march=rv32im -mabi=ilp32 -nostdlib -nostartfiles -ffreestanding -O1

# --- default: run the hand-assembled core test ---
all: sim.out
	vvp sim.out

sim.out: tb_rv.v $(CORE)
	iverilog -g2012 -o $@ tb_rv.v $(CORE)

# --- run a compiled C program on the SoC ---
# usage:  make run C=hello.c
C ?= hello.c
run: sim_soc.out prog.hex
	vvp sim_soc.out

sim_soc.out: tb_soc.v $(SOC)
	iverilog -g2012 -o $@ tb_soc.v $(SOC)

prog.hex: $(C) crt0.s link.ld
	$(TOOL)-gcc $(CFLAGS) -T link.ld -o prog.elf crt0.s $(C)
	$(TOOL)-objcopy -O binary prog.elf prog.bin
	python3 bin2hex.py prog.bin prog.hex

# --- standalone unit tests ---
test-alu:
	iverilog -g2012 -o sim_alu.out tb_alu.v alu.v && vvp sim_alu.out
test-regfile:
	iverilog -g2012 -o sim_rf.out tb_regfile.v regfile.v && vvp sim_rf.out
test-muldiv:
	iverilog -g2012 -o sim_md.out tb_muldiv.v muldiv.v && vvp sim_md.out
test-csr:
	iverilog -g2012 -o sim_csr.out tb_csr.v csr.v && vvp sim_csr.out
test-branch:
	iverilog -g2012 -o sim_bu.out tb_branch_unit.v branch_unit.v && vvp sim_bu.out
test-imm:
	iverilog -g2012 -o sim_imm.out tb_imm_gen.v imm_gen.v && vvp sim_imm.out

tests: test-alu test-regfile test-muldiv test-csr test-branch test-imm

# --- schematic ---
viz:
	./visualize.sh riscv_core

clean:
	rm -f *.out *.vcd *.json *.svg prog.elf prog.bin prog.hex

.PHONY: all run tests test-alu test-regfile test-muldiv test-csr test-branch test-imm viz clean
