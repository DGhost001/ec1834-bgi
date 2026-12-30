#!/usr/bin/env python3
"""real.py [--dump] [SCENE...]: run the scenes on the real EC 1834.

The console of the EC 1834 is on COM1 (CTTY COM1), in the folder with SCENE.EXE,
EC1834.BGI and TRIP.CHR; a webcam looks at the monitor. Every scene is drawn, a
picture is taken (build/real/Rn.png) and the screen is read back by the
driver. Its checksums, one for 16 rows, are compared with those of 86Box:
run "run.py --sums" with the same build before.
--dump leaves the screen as Dn.RAW on the EC 1834, to look for wrong pixels.

Environment: SERIAL (/dev/ttyUSB0), CAMERA (/dev/video0), CORNERS (corners of
the monitor's picture in the camera's: x,y from top left, clockwise)."""
import argparse
import os
import re
import subprocess
import sys
import time

import numpy as np
import serial
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'build', 'real')
LOG = os.path.join(HERE, '..', 'build', 'test', 'log.txt')
CORNERS = os.environ.get('CORNERS', '750,272 1412,166 1408,698 722,664')
PROMPT = re.compile(rb'[A-Z]:\\[^>\r\n]*> *$')
NO_VE89 = 24        # needs another CONFIG.SYS


class Console:
    def __init__(self):
        self.s = serial.Serial(os.environ.get('SERIAL', '/dev/ttyUSB0'), 2400, timeout=0.1, rtscts=True)
        time.sleep(0.3)
        self.s.reset_input_buffer()

    def send(self, text):
        for c in text.encode():     # DOS loses characters that come too fast
            self.s.write(bytes([c]))
            time.sleep(0.03)

    def until(self, pattern, timeout):
        """Everything up to the pattern, or None after the timeout."""
        buf = b''
        end = time.time() + timeout
        while time.time() < end:
            buf += self.s.read(self.s.in_waiting or 1)
            text = re.sub(rb'\x1b\[[0-9;]*[a-zA-Z]', b'', buf)
            if re.search(pattern, text):
                return text.decode('cp437')
        print('no answer in %d s, got: %r' % (timeout, buf[-300:]))
        return None


def camera(n):
    raw = '%s/cam.png' % OUT
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-f', 'v4l2', '-input_format', 'mjpeg',
                    '-video_size', '1920x1080', '-i', os.environ.get('CAMERA', '/dev/video0'),
                    '-vf', 'select=gte(n\\,25)', '-frames:v', '1', raw],
                   stderr=subprocess.DEVNULL, timeout=20)
    # only the monitor is kept, straightened
    dst = [(0, 0), (959, 0), (959, 719), (0, 719)]
    src = [tuple(map(float, c.split(','))) for c in CORNERS.split()]
    a = []
    for (x, y), (u, v) in zip(dst, src):
        a += [[x, y, 1, 0, 0, 0, -u * x, -u * y], [0, 0, 0, x, y, 1, -v * x, -v * y]]
    k = np.linalg.solve(np.array(a, float), np.array(src).ravel())
    Image.open(raw).transform((960, 720), Image.PERSPECTIVE, k, Image.BICUBIC).save('%s/R%d.png' % (OUT, n))
    os.remove(raw)


def reference():
    ref = {}
    for l in open(LOG):
        n, text = l.rstrip('\n').split(' ', 1)
        if n.isdigit():
            ref.setdefault(int(n), []).append(text)
    return ref


def vga_sums(n):
    """The checksums of SCENE.PAS for the picture of Borland's VGA driver."""
    path = '%s/../test/ref/V%d.RAW' % (OUT, n)
    if not os.path.exists(path):
        return None
    words = np.fromfile(path, dtype='<u2').reshape(-1, 160)
    text = ''
    for y in range(0, len(words), 16):
        total = 0
        for w in words[y:y + 16].ravel().tolist():
            total = ((total << 1 | total >> 15) + w) & 0xffff
        text += '%04X' % total
    return 'sums0 ' + text


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--dump', action='store_true')
    ap.add_argument('scene', nargs='*', type=int)
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    ref = reference()
    con = Console()
    con.send('\r')
    if not con.until(PROMPT, 10):
        return 1
    failed = 0
    for n in a.scene or [n for n in range(31) if n != NO_VE89]:
        con.s.reset_input_buffer()
        start = time.time()
        con.send('SCENE %s %d\r' % ('D' if a.dump else 'R', n))
        out = con.until(rb'READY %d\r|InitGraph -?\d+,[^\r]*\r' % n, 150)
        if out is None:
            return 1        # it hangs: nothing more can be done from here
        drawn = time.time() - start
        rest = ''
        if 'READY' in out:
            time.sleep(2)       # the monitor needs time for a new mode
            camera(n)
            con.send(' ')
            rest = con.until(PROMPT, 150)
            if rest is None:
                return 1
        lines = re.findall(r'^%d (.*?)\r*$' % n, (out + rest).replace('\r\n', '\n'), re.M)
        with open(OUT + '/log.txt', 'a') as f:
            f.write(''.join('%d %s\n' % (n, l) for l in lines))
        want = ref.get(n, [])
        if a.dump:
            print(n, lines)
            continue
        bad = []
        note = 'same as 86Box'
        for i in range(max(len(want), len(lines))):
            w, g = [l[i] if i < len(l) else 'nothing' for l in (want, lines)]
            if g.startswith('time ') and w.startswith('time '):
                us = [int(x.split()[1]) / 1000 for x in (w, g)]
                print('   %-24s 86Box %8.1f ms, real %8.1f ms' % (w.split(' us ')[1], *us))
            elif g.startswith('sums') and w[:5] == g[:5] and len(w) == len(g):
                rows = [r * 16 for r in range((len(g) - 6) // 4) if g[6 + r * 4:10 + r * 4] != w[6 + r * 4:10 + r * 4]]
                if g == vga_sums(n):
                    note = 'same as VGA'    # true circles: 86Box is a pixel off
                elif rows:
                    bad.append('page %s differs in the 16 rows from %s' % (g[4], rows))
            elif g != w and not w.startswith('int 1F'):
                bad.append('%r instead of %r' % (g, w))
        failed += bool(bad)
        print('%2d %5.1f s  %s' % (n, drawn, '; '.join(bad) or note), flush=True)
    return failed > 0


if __name__ == '__main__':
    sys.exit(main())
