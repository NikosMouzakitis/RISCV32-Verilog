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

# --- official ISA compliance tests (riscv-tests, vendored in tests/) ---
#   make isa                      # build + run every test, print summary
#   make isa-one T=rv32ui/add     # run one test with a waveform (tests/build/add.vcd)
#
# Each test is a .S from upstream riscv-tests, built against our own tiny
# env (tests/env/riscv_test.h) and run on the SoC by tests/tb_isa.v.
# ma_data is skipped: it tests misaligned loads/stores, which we neither
# support in hardware nor trap on.
ISA_DIR   = tests/riscv-tests/isa
ISA_BUILD = tests/build
RV32UI = simple add addi and andi auipc beq bge bgeu blt bltu bne fence_i \
         jal jalr lb lbu lh lhu lw ld_st lui or ori sb sh sw st_ld \
         sll slli slt slti sltiu sltu sra srai srl srli sub xor xori
RV32UM = div divu mul mulh mulhsu mulhu rem remu
ISA_TESTS = $(addprefix rv32ui/,$(RV32UI)) $(addprefix rv32um/,$(RV32UM))
ISA_HEX   = $(patsubst %,$(ISA_BUILD)/%.hex,$(ISA_TESTS))
ISA_FLAGS = -march=rv32im_zicsr_zifencei -mabi=ilp32 -nostdlib -nostartfiles \
            -Itests/env -I$(ISA_DIR)/macros/scalar -T link.ld -Wl,--no-warn-rwx-segments

$(ISA_BUILD)/%.hex: $(ISA_DIR)/%.S tests/env/riscv_test.h link.ld
	@mkdir -p $(dir $@)
	@$(TOOL)-gcc $(ISA_FLAGS) -o $(@:.hex=.elf) $<
	@$(TOOL)-objdump -d $(@:.hex=.elf) > $(@:.hex=.lst)
	@$(TOOL)-objcopy -O binary $(@:.hex=.elf) $(@:.hex=.bin)
	@python3 bin2hex.py $(@:.hex=.bin) $@ > /dev/null

sim_isa.out: tests/tb_isa.v $(SOC)
	iverilog -g2012 -o $@ tests/tb_isa.v $(SOC)

isa: sim_isa.out $(ISA_HEX)
	@rm -f $(ISA_BUILD)/results.txt
	@for t in $(ISA_TESTS); do \
	    vvp -n sim_isa.out +HEX=$(ISA_BUILD)/$$t.hex +NAME=$$t \
	        | grep -E '^(PASS|FAIL|TIMEOUT)' | tee -a $(ISA_BUILD)/results.txt; \
	done
	@echo "----"
	@p=$$(grep -c '^PASS' $(ISA_BUILD)/results.txt); \
	 n=$$(wc -l < $(ISA_BUILD)/results.txt); \
	 echo "$$p / $$n passed"; [ $$p -eq $$n ]

T ?= rv32ui/add
isa-one: sim_isa.out $(ISA_BUILD)/$(T).hex
	vvp -n sim_isa.out +HEX=$(ISA_BUILD)/$(T).hex +NAME=$(T) +VCD=$(ISA_BUILD)/$(T).vcd
	@echo "listing: $(ISA_BUILD)/$(T).lst   waves: $(ISA_BUILD)/$(T).vcd"

# --- schematic ---
viz:
	./visualize.sh riscv_core

clean:
	rm -f *.out *.vcd *.json *.svg prog.elf prog.bin prog.hex
	rm -rf $(ISA_BUILD)

.PHONY: all run isa isa-one tests test-alu test-regfile test-muldiv test-csr test-branch test-imm viz clean
