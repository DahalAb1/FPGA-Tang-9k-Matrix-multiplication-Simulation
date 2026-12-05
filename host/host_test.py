#!/usr/bin/env python3
"""Send matrix pairs over the Tang Nano 9K USB serial port and verify replies.

Wire protocol (matches rtl/fpga_uart_top.sv):
  Request: 16 bytes A + 16 bytes B, both row-major uint8.
  Response: 16 uint18 values, each sent in 3 little-endian bytes.
"""
import argparse
import random
import sys
import time

try:
    import serial
    from serial.tools import list_ports
except ImportError:
    print('Missing pyserial. Run: python3 -m pip install pyserial', file=sys.stderr)
    raise SystemExit(2)


def reference(a, b):
    return [sum(a[r*4 + k] * b[k*4 + c] for k in range(4))
            for r in range(4) for c in range(4)]


def cases():
    ident = [int(i//4 == i%4) for i in range(16)]
    yield 'identity', list(range(1, 17)), ident
    yield 'maximum', [255] * 16, [255] * 16
    random_gen = random.Random(2026)
    for test_index in range(10):
        yield (f'random-{test_index+1}',
               [random_gen.randrange(256) for _ in range(16)],
               [random_gen.randrange(256) for _ in range(16)])


def show_ports():
    ports = list(list_ports.comports())
    if not ports:
        print('No serial devices found. Check the USB data cable / board connection.')
    for p in ports:
        print(f'{p.device}  {p.description}')


def read_exact(conn, size, timeout_sec=3.0):
    # Serial read() may return fewer bytes than requested.
    result = bytearray()
    deadline = time.monotonic() + timeout_sec
    while len(result) < size and time.monotonic() < deadline:
        result.extend(conn.read(size - len(result)))
    if len(result) != size:
        raise TimeoutError(f'Received {len(result)}/{size} bytes. '
                           'Check reset, RX/TX pins, USB serial port, baud, or FPGA timing.')
    return bytes(result)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--list', action='store_true', help='List available serial ports')
    parser.add_argument('--port', help='Serial device, e.g. /dev/cu.usbserial-...')
    args = parser.parse_args()
    if args.list:
        show_ports()
        return
    if not args.port:
        parser.error('pass --port /dev/cu.YOUR_DEVICE or use --list')

    with serial.Serial(args.port, baudrate=115200, bytesize=8,
                       parity='N', stopbits=1, timeout=0.1,
                       write_timeout=3) as conn:
        conn.reset_input_buffer()
        print(f'Connected to {args.port} at 115200 baud.')
        print('Make sure S1 was pressed and released after FPGA programming.')
        for name, a, b in cases():
            payload = bytes(a + b)
            conn.write(payload)
            conn.flush()
            reply = read_exact(conn, 48)
            actual = [int.from_bytes(reply[i*3:i*3+3], 'little')
                      for i in range(16)]
            expected = reference(a, b)
            if actual != expected:
                print(f'FAIL {name}:', file=sys.stderr)
                for idx, (got, want) in enumerate(zip(actual, expected)):
                    if got != want:
                        print(f'  C[{idx//4}][{idx%4}]: got {got}, expected {want}',
                              file=sys.stderr)
                raise SystemExit(1)
            print(f'PASS {name}')
    print('ALL 12 PHYSICAL UART TESTS PASSED')


if __name__ == '__main__':
    main()
