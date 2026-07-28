#!/usr/bin/env python3
# bin2hex.py — convert a raw binary into word-per-line hex for Verilog $readmemh.
#
# Usage:
#   python3 bin2hex.py prog.bin prog.hex
#   python3 bin2hex.py prog.bin           # writes prog.hex next to it
#
# Each output line is one 32-bit little-endian word as 8 hex digits, which is
# what $readmemh expects when loading a  reg [31:0] mem []  array.

import sys
import struct

def main():
    if len(sys.argv) < 2:
        print("usage: python3 bin2hex.py <input.bin> [output.hex]")
        sys.exit(1)

    inp = sys.argv[1]
    out = sys.argv[2] if len(sys.argv) > 2 else inp.rsplit('.', 1)[0] + '.hex'

    with open(inp, 'rb') as f:
        data = f.read()

    # pad up to a multiple of 4 bytes so we can read whole words
    if len(data) % 4:
        data += b'\x00' * (4 - len(data) % 4)

    with open(out, 'w') as f:
        for i in range(0, len(data), 4):
            word = struct.unpack('<I', data[i:i+4])[0]   # little-endian
            f.write('%08x\n' % word)

    print("wrote %s: %d words (%d bytes)" % (out, len(data)//4, len(data)))

if __name__ == '__main__':
    main()
