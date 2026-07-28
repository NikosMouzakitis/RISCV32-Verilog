all:
	iverilog -g2012 -o sim.out tb_rv32.v rv-core.v
clean:
	rm wave.vcd sim.out
