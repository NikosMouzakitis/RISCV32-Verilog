all:
	# 1. compile C + startup into an ELF for pure RV32I
	riscv64-unknown-elf-gcc -march=rv32i -mabi=ilp32 -nostdlib -nostartfiles \
    -ffreestanding -T link.ld -o prog.elf crt0.s hello.c
	# 2. extract raw binary, convert to hex words
	riscv64-unknown-elf-objcopy -O binary prog.elf prog.bin
	python3 bin2hex.py prog.bin  # the little converter script
	# 3. simulate
	iverilog -g2012 -o sim_soc.out tb_soc.v soc.v riscv_core.v regfile.v alu.v \
    alu_control.v imm_gen.v lsu.v dmem.v branch_unit.v csr.v muldiv.v
