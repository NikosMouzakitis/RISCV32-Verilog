all:
	iverilog -g2012 -o sim.out tb_rv32.v rv-core.v regfile.v alu.v alu_control.v dmem.v imm_gen.v lsu.v
view:
	gtkwave wave.vcd
clean:
	rm wave.vcd sim.out *.json *.svg
