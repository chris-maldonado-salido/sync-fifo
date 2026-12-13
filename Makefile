# Sync FIFO simulation
#   make                build (if needed) and run the default test
#   make TOP=other_tb   build and run a different testbench
#   make directed       run directed_tb
#   make simple         run simple_tb
#   make lint           lint the RTL and the testbench (TOP)
#   make waves          open the waveform
#   make clean          delete build outputs

TOP    ?= directed_tb

RTL    = rtl/sync_fifo.sv
TB     = tb/fifo_if.sv tb/$(TOP).sv

VFLAGS = --binary --timing --trace-vcd -Wall -Wno-fatal --top-module $(TOP)

SIM    = obj_dir/V$(TOP)

.PHONY: all run lint waves clean directed simple

all: run

$(SIM): $(RTL) $(TB)
	verilator $(VFLAGS) $(RTL) $(TB)

run: $(SIM)
	./$(SIM)

lint:
	verilator --lint-only -Wall --timing --top-module $(TOP) $(RTL) $(TB)

directed:
	$(MAKE) TOP=directed_tb

simple:
	$(MAKE) TOP=simple_tb

waves:
	gtkwave dump.vcd &

clean:
	rm -rf obj_dir dump.vcd