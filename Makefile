# Makefile — build and run the RV32IM core.

# --- source lists ---
# Which top-level core file to build. Both files define `module riscv_core`
# with the same ports, so everything else (soc.v, testbenches) works with either:
#   make isa                          # single-cycle (riscv_core.v)
#   make isa CORE_TOP=riscv_pipe.v    # pipeline     (riscv_pipe.v)
CORE_TOP ?= riscv_core.v

# Architecture switch for the effective-address path (see riscv_core.v):
#   make isa          # AGU=1 (default): dedicated rs1+imm adder (agu.v)
#   make isa AGU=0    # baseline: address from the ALU (defines NO_AGU)
# Applies to every simulation, lint, arch and the LibreLane flow.
AGU ?= 1
DEFS = $(if $(filter 0,$(AGU)),-DNO_AGU)
CORE = $(CORE_TOP) regfile.v alu.v alu_control.v imm_gen.v agu.v lsu.v \
       dmem.v branch_unit.v csr.v muldiv.v
SOC  = soc.v $(CORE)

TOOL = riscv64-unknown-elf
CFLAGS = -march=rv32im -mabi=ilp32 -nostdlib -nostartfiles -ffreestanding -O1

# --- default: run the hand-assembled core test ---
all: sim.out
	vvp sim.out

sim.out: tb_rv.v $(CORE) .core_sel
	iverilog -g2012 $(DEFS) -o $@ tb_rv.v $(CORE)

# .core_sel remembers which CORE_TOP / AGU the simulators were last built
# with; when you switch it changes, so every sim_*.out gets rebuilt.
.core_sel: FORCE
	@echo '$(CORE_TOP) AGU=$(AGU)' | cmp -s - $@ || echo '$(CORE_TOP) AGU=$(AGU)' > $@
FORCE:

# --- run a compiled C program on the SoC ---
# usage:  make run C=hello.c
C ?= hello.c
run: sim_soc.out prog.hex prog.asm
	vvp sim_soc.out

# disassembly listing (+ GTKWave PC translate filter) to read next to the waves
prog.asm: prog.hex disasm.py
	python3 disasm.py prog.elf prog.asm

sim_soc.out: tb_soc.v $(SOC) .core_sel
	iverilog -g2012 $(DEFS) -o $@ tb_soc.v $(SOC)

prog.hex: $(C) crt0.s link.ld
	$(TOOL)-gcc $(CFLAGS) -T link.ld -o prog.elf crt0.s $(C)
	$(TOOL)-objcopy -O binary prog.elf prog.bin
	python3 bin2hex.py prog.bin prog.hex

# --- bare-core assembly test (no SoC): make asm  [ASM=asm/foo.s] ---
ASM ?= asm/mul_test.s
ASM_BASE = $(basename $(ASM))

asm: $(ASM_BASE).hex sim_asm.out
	vvp sim_asm.out +HEX=$(ASM_BASE).hex +VCD=$(ASM_BASE).vcd

$(ASM_BASE).hex: $(ASM) link.ld
	$(TOOL)-gcc $(CFLAGS) -T link.ld -o $(ASM_BASE).elf $(ASM)
	$(TOOL)-objdump -d $(ASM_BASE).elf > $(ASM_BASE).lst
	$(TOOL)-objcopy -O binary $(ASM_BASE).elf $(ASM_BASE).bin
	python3 bin2hex.py $(ASM_BASE).bin $@

# assemble (if the .s changed), simulate to a fresh VCD, then open GTKWave
# with signals preloaded by asm/<name>.tcl (if it exists)
#   make wave                    # asm/mul_test.s
#   make wave ASM=asm/foo.s
wave: asm
	gtkwave $(ASM_BASE).vcd $(if $(wildcard $(ASM_BASE).tcl),-S $(ASM_BASE).tcl)

sim_asm.out: asm/tb_core_asm.v $(CORE) .core_sel
	iverilog -g2012 $(DEFS) -o $@ asm/tb_core_asm.v $(CORE)

# --- your own assembly program: make custom  (edits go in custom-asm/prog.s) ---
CUSTOM = custom-asm/prog

custom: $(CUSTOM).hex sim_custom.out
	vvp sim_custom.out +HEX=$(CUSTOM).hex +VCD=$(CUSTOM).vcd

$(CUSTOM).hex: $(CUSTOM).s link.ld
	$(TOOL)-gcc $(CFLAGS) -T link.ld -o $(CUSTOM).elf $(CUSTOM).s
	$(TOOL)-objdump -d $(CUSTOM).elf > $(CUSTOM).lst
	$(TOOL)-objcopy -O binary $(CUSTOM).elf $(CUSTOM).bin
	python3 bin2hex.py $(CUSTOM).bin $@

sim_custom.out: custom-asm/tb_custom.v $(CORE) .core_sel
	iverilog -g2012 $(DEFS) -o $@ custom-asm/tb_custom.v $(CORE)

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

sim_isa.out: tests/tb_isa.v $(SOC) .core_sel
	iverilog -g2012 $(DEFS) -o $@ tests/tb_isa.v $(SOC)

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

# --- lint: static checks with Verilator (no simulation) ---
#   make lint                        # single-cycle core
#   make lint CORE_TOP=riscv_pipe.v  # pipeline
lint:
	verilator --lint-only -Wall $(DEFS) --top-module riscv_core $(filter-out dmem.v,$(CORE))

# --- ASIC flow: RTL -> sky130 layout with LibreLane (runs in Docker) ---
#   make asic                    # full flow on riscv_core (config in asic/config.json)
#   make asic AGU=0 TAG=no_agu   # baseline architecture, run dir asic/runs/no_agu
#   make asic CORE_TOP=riscv_pipe.v TAG=pipe   # the 5-stage pipeline
#   make asic-view     # open the last run's layout in KLayout
#   make asic-gui      # open the last run in the OpenROAD GUI (timing, cells)
#   make asic-3d       # 3D (2.5D) view of the last run in native KLayout
#   make asic-compare A=no_agu B=agu   # side-by-side report of two runs
#                                      # (default: the two newest runs)
# Results: asic/runs/<TAG or RUN_timestamp>/  (final/metrics.csv, STA reports, GDS)
# A run with an existing TAG is overwritten.
# PYTHONPATH is cleared so the ROS install's Python packages don't leak in.
LIBRELANE = env -u PYTHONPATH $(HOME)/.venvs/librelane/bin/python -m librelane --dockerized

TAG ?=
# clock period in ns for make asic (empty: the value in asic/config.json)
PERIOD ?=
comma := ,
space := $(subst ,, )
# Source list for LibreLane follows CORE_TOP (asic/config.json lists the
# single-cycle files; for another top they are overridden on the command line)
ASIC_SRCS = $(subst $(space),$(comma),$(addprefix $(CURDIR)/,$(filter-out dmem.v,$(CORE))))
asic:
	$(LIBRELANE) $(if $(filter 0,$(AGU)),-c VERILOG_DEFINES=NO_AGU) \
	    $(if $(filter-out riscv_core.v,$(CORE_TOP)),-c VERILOG_FILES=$(ASIC_SRCS)) \
	    $(if $(PERIOD),-c CLOCK_PERIOD=$(PERIOD)) \
	    $(if $(TAG),--run-tag $(TAG) --overwrite) asic/config.json
asic-view:
	$(LIBRELANE) --last-run --flow openinklayout asic/config.json
asic-gui:
	$(LIBRELANE) --last-run --flow openinopenroad asic/config.json
asic-3d:
	asic/view3d.sh
asic-compare:
	python3 asic/compare.py $(A) $(B)

# --- gate-level schematic (yosys + netlistsvg) ---
viz:
	./visualize.sh riscv_core

# --- architectural block diagram (module hierarchy, not the gate netlist) ---
# One box per module instance, one labelled edge per wire between them.
# usage:  make arch            # riscv_core (default)
#         make arch TOP=soc
# Needs yosys + graphviz (dot). Elaborating from soc puts the whole tree in
# scope, so a single hier.json serves every module.
TOP ?= riscv_core

arch: $(TOP)_arch.svg

hier.json: $(SOC) .core_sel
	yosys -q -p "read_verilog -sv $(DEFS) $(SOC); hierarchy -top soc; proc; write_json $@"

# NOTE: proc is required (JSON can't hold processes), but do NOT add synth or
# flatten here -- those lower instances into gates and you lose the block view.
$(TOP)_arch.svg: hier.json blockdiag.py
	python3 blockdiag.py hier.json $(TOP) | dot -Tsvg -o $@
	@echo "wrote $@  (open in a browser)"

clean:
	rm -f *.out *.vcd *.json *.svg prog.elf prog.bin prog.hex prog.asm prog.pcfilter \
	      asm/*.elf asm/*.bin asm/*.hex asm/*.lst asm/*.vcd \
	      custom-asm/*.elf custom-asm/*.bin custom-asm/*.hex custom-asm/*.lst custom-asm/*.vcd
	rm -rf $(ISA_BUILD) .core_sel

.PHONY: FORCE all run asm custom wave isa isa-one lint asic asic-view asic-gui asic-3d asic-compare tests test-alu test-regfile test-muldiv test-csr test-branch test-imm viz arch clean
