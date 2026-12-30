IVERILOG ?= iverilog
VVP ?= vvp
GTKWAVE ?= gtkwave
.PHONY: all sim wave clean
all: sim

sim:
	$(IVERILOG) -g2012 -s tb_asynch_fifo -o sim.out rtl/async_fifo.sv tb/tb_asynch_fifo.sv
	$(VVP) sim.out

wave:
	$(GTKWAVE) async_fifo.vcd

clean:
	rm -f sim.out async_fifo.vcd
