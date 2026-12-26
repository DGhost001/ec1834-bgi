#!/usr/bin/env python3
"""mkbgi.py IN.BIN OUT.BGI NAME: put the BGI loader header before a driver.

Writes the same bytes as Borland's BH.EXE, but needs no DOS."""
import struct
import sys

HEADER = 0xA0

src, dst, name = sys.argv[1:4]
code = open(src, 'rb').read()
if HEADER + len(code) > 0xFFFF:
    sys.exit('driver is too large')
text = ('BGI Device Driver (%s) 2.00 - May 24 1989\r\n'
        'Copyright (c) 1987,1989 Borland International\r\n' % name).encode()
info = struct.pack('<HHHBBBB', HEADER, 0, len(code), 2, 0, 1, 1)
head = (b'pk\x08\x08' + text + b'\0\x1a' + info).ljust(0x80, b'\0')
head += info + bytes([len(name)]) + name.encode()
if len(head) > HEADER:
    sys.exit('driver name is too long')
open(dst, 'wb').write(head.ljust(HEADER, b'\0') + code)
