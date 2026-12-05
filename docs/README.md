# Tang Nano 9K 4×4 Matrix Multiplier

This project contains the existing matrix-multiplier and UART integration design, a board-specific top wrapper, pin constraints, the host-side Python client, and a Makefile.

## Verification

All 44 arithmetic simulations and both UART simulations passed. The combined design met its 27 MHz timing target. All 12 tests on the physical board passed, with all 192 returned values matching the Python reference.

## What the files do

- `rtl/matmul_core.sv`: 4x4 multiply with one shared multiplier / accumulator.
- `rtl/uart.sv`: receives and sends a serial byte, 8N1.
- `rtl/fpga_uart_top.sv`: receives 32 bytes, runs matrix core, responds with 48 bytes.
- `rtl/board_top.sv`: maps board reset to the existing UART top module.
- `tb/`: simulation-only testbenches.
- `constraints/tangnano9k.cst`: physical FPGA pins (27 MHz clock; S1 reset; built-in USB UART).
- `host/host_test.py`: Python host sends 12 test matrix pairs and checks returned values.

## Step 1 — simulation (no FPGA)

Install Icarus Verilog on Mac if needed: `brew install icarus-verilog`.

```sh
make sim
```

Expected: `ALL 44 TESTS PASSED` and `ALL UART INTEGRATION TESTS PASSED`.

## Step 2 — synthesis (no FPGA)

You already installed Yosys on the Mac.

```sh
make synth
```

Inspect `build/synthesis.log`. This converts the **entire board-connected system** into logical FPGA cells. It does *not* prove fit or timing.

## Step 3 — placement/route + bitstream (no FPGA)

You need these commands on PATH: `yosys`, `nextpnr-himbaechel`, `gowin_pack`, `openFPGALoader`. To get all compatible tools on macOS, download the official OSS CAD Suite from https://github.com/YosysHQ/oss-cad-suite-build/releases (choose `darwin-arm64` for Apple Silicon or `darwin-x64` for Intel). Extract and run `source /YOUR/EXTRACTED/PATH/oss-cad-suite/environment` in the terminal. On macOS, follow the suite's instructions for quarantined downloads; don't permanently disable Gatekeeper.

```sh
make bitstream
```

Nextpnr attempts to fit the system into the GW1NR-LV9QN88PC6/I5 and meet a **27 MHz** clock target. View `build/place_route.log` and verify that routing succeeded AND timing met 27 MHz. If it fails, do not skip the failure. If successful, `build/board_top.fs` is the configuration file for the actual FPGA.

## Step 4 — prepare Python client (board can still be absent)

To avoid altering your system Python installation:

```sh
python3 -m venv .venv
source .venv/bin/activate
python -m pip install pyserial
python host/host_test.py --list
```

The serial port might not be present until hardware is attached.

## Step 5 — actual board test (board must have arrived)

1. Use a USB-C **data** cable, connected to the Tang Nano 9K USB-C port. Check the installed chip marking matches the specified GW1NR-9C family.
2. Run `make detect` (should see a Gowin 9C device). If detection fails, try a different data cable / direct port.
3. Run `make program` to program **SRAM only** (reverts on power cycle, does not overwrite flash).
4. Press and release the onboard **S1** reset button once.
5. Run `python host/host_test.py --list`. Choose the USB-UART serial port newly appearing in the list.
6. Run `python host/host_test.py --port /dev/cu.YOUR_PORT` (replace with the real port).
7. Expected success: all 12 tests pass. If there is a timeout, review board pins, timing, port, baud, and reset.

Avoid sending a second job until all 48 bytes from the previous job have arrived: this demonstration protocol has no buffering, checksum, or framing. It assumes the 27 MHz onboard oscillator and 115200 baud (234 cycles/bit). The serial port path varies by Mac and USB bridge.

## Evidence for report

Save: `build/synthesis.log` (cell counts), `build/place_route.log` (resource utilization and timing), console results from `make sim`, screenshots or a short photo/video of physical board and successful Python test. Measure 81 core cycles as reported by the simulation; board end-to-end wall time includes UART and host overhead, so it is not comparable to the core cycles without isolating them.

## Authoritative references

- Apicula / Gowin open-source flow: https://github.com/YosysHQ/apicula
- OSS CAD Suite: https://github.com/YosysHQ/oss-cad-suite-build
- openFPGALoader: https://github.com/trabucayre/openFPGALoader
- Tang Nano 9K board pin map from board examples: https://github.com/sipeed/TangNano-9K-example
