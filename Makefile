all:
	iverilog -g2012 -o sim.out tb_rv32.v rv-core.v regfile.v alu.v alu_control.v
view:
	gtkwave wave.vcd
clean:
	rm wave.vcd sim.out
