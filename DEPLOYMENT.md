# Tang Nano 9K deployment

From this project directory, enable the installed OSS CAD Suite in each terminal:

```sh
source "$HOME/fpga-tools/oss-cad-suite/environment"
make sim
make bitstream
```

The build produces `build/board_top.fs` and logs in `build/`. Place and route must report a pass at 27 MHz. If tools are missing, check the suite installation path and source the environment again.

Connect the Tang Nano 9K's USB-C JTAG/UART port to the Mac with a data-capable cable. Check `make detect` and list serial devices with:

```sh
python3 -m venv .venv
.venv/bin/python -m pip install -r host/requirements.txt
.venv/bin/python host/host_test.py --list
```

Identify the newly appearing `/dev/cu.*` port. With the board connected, program SRAM temporarily (configuration is lost on power-off):

```sh
make program
```

Press and release S1, then run:

```sh
.venv/bin/python host/host_test.py --port /dev/cu.YOUR_PORT
```

The program sends two row-major 4×4 unsigned-byte matrices and expects 16 row-major results, each three bytes little-endian, at 115200 baud, 8N1. Twelve PASS lines and the final success message indicate the results matched the software reference. A timeout or short reply calls for checking the port, data cable, programming, reset, and UART wiring; mismatches indicate a data or hardware issue. If detection fails, check the cable, board power, and USB permissions. Reset before retrying after an incomplete transaction.
