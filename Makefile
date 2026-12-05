# Tang Nano 9K 4x4 matrix multiplier + UART
SHELL := /bin/sh
DEVICE := GW1NR-LV9QN88PC6/I5
FAMILY := GW1N-9C
RTL := rtl/matmul_core.sv rtl/uart.sv rtl/fpga_uart_top.sv rtl/board_top.sv
TOP := board_top

.PHONY: sim synth bitstream program detect clean

build:
	mkdir -p build

sim: build
	iverilog -g2012 -s stress_test -o build/stress.vvp rtl/matmul_core.sv tb/stress_test.sv
	vvp build/stress.vvp
	iverilog -g2012 -s uart_system_test -o build/uart.vvp rtl/matmul_core.sv rtl/uart.sv rtl/fpga_uart_top.sv tb/uart_system_test.sv
	vvp build/uart.vvp

synth: build
	yosys -p 'read_verilog -sv $(RTL); synth_gowin -top $(TOP) -json build/board_top.json; stat' > build/synthesis.log
	@echo 'Synthesis finished. Summary:'
	@tail -n 45 build/synthesis.log

bitstream: synth
	nextpnr-himbaechel --json build/board_top.json --write build/board_top_pnr.json --device '$(DEVICE)' --vopt family=$(FAMILY) --vopt cst=constraints/tangnano9k.cst --freq 27 > build/place_route.log 2>&1 || { cat build/place_route.log; exit 1; }
	@echo 'Placement and timing summary:'
	@tail -n 35 build/place_route.log
	gowin_pack -d $(FAMILY) -o build/board_top.fs build/board_top_pnr.json
	@ls -lh build/board_top.fs

detect:
	openFPGALoader --detect

# Loads SRAM only. It does not overwrite persistent flash.
program:
	@test -f build/board_top.fs || { echo 'Run make bitstream first'; exit 1; }
	openFPGALoader -m -b tangnano9k build/board_top.fs

clean:
	rm -rf build
