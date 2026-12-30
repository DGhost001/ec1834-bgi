#!/usr/bin/env python3
"""run.py [--accept] [--bgi FILE] [SCENE...]: compare the driver with VGA.

Draws the scenes of SCENE.PAS with build/EC1834.BGI on the EC 1834 of 86Box
and with Borland's EGAVGA.BGI in DOSBox, and counts the pixels that differ.
expected.json has the counts accepted so far: more than that is a failure.
--accept stores the new counts. Pictures: build/test/cmpN.png, VGA, EC 1834
and the difference (red missing, green too much, yellow wrong colour).

Environment: X86BOX (folder with harness/ and disks/), TREE (86Box source
tree with a build), TP7 (Turbo Pascal 7)."""
import argparse
import json
import os
import shutil
import socket
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'build', 'test')
X86BOX = os.environ.get('X86BOX', os.path.expanduser('~/Programmieren/x86_box'))
TREE = os.environ.get('TREE', X86BOX + '/86Box-timing')
TP7 = os.environ.get('TP7', os.path.expanduser('~/games/TP7'))

NAMES = ['colour bars', 'lines', 'bars', 'rectangles, 3D bar', 'ellipses, pies',
         'text', 'pixels', 'viewport', 'images', 'flood fill', 'line styles',
         'polygon', '640x350, page 1', 'tiny shapes', 'full bar', 'clear',
         'xor lines', 'palette', 'colour over colour', 'true circles',
         'aspect ratio', 'timing', '640x400, page 1', 'mode changes', 'without VE89.SYS',
         'background, palette', 'flood, no memory', 'ellipses, arcs',
         'clipped', 'larger than screen', 'pattern edges']
TIMING = 21
NO_VE89 = 24
FLOOD_MEM = 26
# Scenes that are checked by their log. -2, grNotDetected, becomes 254 in Turbo
# Pascal's kernel.
LOGS = {NO_VE89: 'InitGraph 254, BIOS mode 3', FLOOD_MEM: 'flood 0:4 0:4 -7:0 4'}
# Scenes with messages that have to be the same as with VGA
SAME_LOG = (6, 9, 19, 25, 27, 29)
# Circles and ellipses by the GDC may be one pixel off. Here a pixel is wrong only
# if the other picture has none of its colour around it. Scenes 9, 22 and 23 have
# ellipses too, but are compared exactly, for the sake of all else in them.
NEAR = (4, 19, 20, 27, 28, 29)
# The windows of scene 28. Each has to look exactly like the left half of the
# picture, 320 pixels before, and between them there must be nothing.
CLIPPED = 28
WINDOWS = ((400, 45, 539, 170), (483, 283, 620, 402))
NO_VGA = (TIMING, NO_VE89, FLOOD_MEM)
# Colour numbers and the default colour they look like, 255 = another one
PALETTES = {17: {1: 4, 2: 14}, 25: {0: 1, 1: 255, 3: 4, 8: 15, 9: 2, 10: 6}}
# Scenes that share an emulator; the slow ones have fewer companions.
GROUPS = [[0, 14], [1, 13, 15], [2, 6], [3, 8, 9], [4, 5], [7, 10, 11, 12],
          [16, 17, 18, 25], [19, 20], [21], [22, 23], [NO_VE89], [FLOOD_MEM], [27], [28, 29], [30]]
FLAG = '0x4f0'
PARTITION = '@@8704'
VGA = [0x000000, 0x0000aa, 0x00aa00, 0x00aaaa, 0xaa0000, 0xaa00aa, 0xaa5500, 0xaaaaaa,
       0x555555, 0x5555ff, 0x55ff55, 0x55ffff, 0xff5555, 0xff55ff, 0xffff55, 0xffffff]


def patch_font(path):
    """Let Borland's driver read the 8x8 font at the pointer at 40:F0, which
    SCENE.PAS sets. It has letters of its own, and no driver of ours could be
    compared with them."""
    code = open(path, 'rb').read()
    start = bytes.fromhex('3c30 7502 b04f 32e4 8bd8 d1e3 d1e3 d1e3')
    end = bytes.fromhex('803e720200')
    a = code.index(start)
    b = code.index(end, a)
    new = bytes.fromhex('32e4 8bd8 d1e3 d1e3 d1e3 33c0 8ec0 26031ef004 268e06f204')
    new += bytes([0xeb, b - a - len(new) - 2])
    open(path, 'wb').write(code[:a] + new + code[a + len(new):])
    bios = open(X86BOX + '/roms/machines/ec1834/ec1834_bios_1988-12-09.bin', 'rb').read()
    open(os.path.dirname(path) + '/FONT.BIN', 'wb').write(bios[0x3a6e:0x3a6e + 1024])


def dosbox():
    """Compile SCENE.PAS and draw the VGA pictures, if anything changed."""
    ref = OUT + '/ref'
    src = open(HERE + '/SCENE.PAS').read()
    if os.path.exists(ref + '/done') and open(ref + '/done').read() == src:
        return
    shutil.rmtree(ref, ignore_errors=True)
    os.makedirs(ref)
    open(ref + '/SCENE.PAS', 'w', newline='').write(src.replace('\n', '\r\n'))
    for f in ('EGAVGA.BGI', 'TRIP.CHR'):
        shutil.copy(TP7 + '/BGI/' + f, ref)
    patch_font(ref + '/EGAVGA.BGI')
    bat = ['D:\\BIN\\TPC /UD:\\UNITS SCENE.PAS > TPC.OUT']
    bat += ['SCENE V %d' % n for n in range(len(NAMES)) if n not in NO_VGA]
    open(ref + '/T.BAT', 'w', newline='').write('\r\n'.join(bat) + '\r\n')
    env = dict(os.environ, SDL_VIDEODRIVER='offscreen', SDL_AUDIODRIVER='dummy')
    subprocess.run(['dosbox', '--noprimaryconf', '--nolocalconf', '-set', 'sdl output=texture',
                    '-set', 'cpu cycles=max', '-c', 'mount c ' + ref, '-c', 'mount d ' + TP7,
                    '-c', 'c:', '-c', 'call T.BAT', '-c', 'exit'],
                   env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=100)
    if not os.path.exists(ref + '/SCENE.EXE') or not os.path.exists(ref + '/V%d.RAW' % max(set(range(len(NAMES))) - set(NO_VGA))):
        sys.exit(open(ref + '/TPC.OUT').read().replace('\r', '\n')[-600:] or 'DOSBox failed')
    open(ref + '/done', 'w').write(src)


def emulate(job):
    """Draw a group of scenes in one emulator; returns the lines of its log."""
    number, scenes, bgi, mode = job
    start = time.time()
    vm = '%s/vm%d' % (OUT, number)
    shutil.rmtree(vm, ignore_errors=True)
    os.makedirs(vm)
    disk = vm + '/hd.img'
    subprocess.run(['cp', '--reflink=auto', X86BOX + '/disks/dcp-hd.img', disk], check=True)
    img = disk + PARTITION
    auto = subprocess.run(['mtype', '-i', img, '::AUTOEXEC.BAT'], capture_output=True, check=True).stdout
    auto = auto.rstrip(b'\x1a\r\n') + b'\r\n' + b''.join(b'SCENE %s %d\r\n' % (mode, n) for n in scenes)
    open(vm + '/AUTOEXEC.BAT', 'wb').write(auto)
    subprocess.run(['mcopy', '-o', '-i', img, vm + '/AUTOEXEC.BAT', OUT + '/ref/SCENE.EXE',
                    OUT + '/ref/TRIP.CHR', '::'], check=True)
    subprocess.run(['mcopy', '-o', '-i', img, bgi, '::EC1834.BGI'], check=True)
    if NO_VE89 in scenes:
        conf = subprocess.run(['mtype', '-i', img, '::CONFIG.SYS'], capture_output=True, check=True).stdout
        open(vm + '/CONFIG.SYS', 'wb').write(
            b'\r\n'.join(l for l in conf.split(b'\r\n') if b've89' not in l.lower()))
        subprocess.run(['mcopy', '-o', '-i', img, vm + '/CONFIG.SYS', '::'], check=True)
    cfg = ['Storage controllers|hdc=xtide', 'Hard disks|hdd_01_parameters=17, 4, 940, 0, ide',
           'Hard disks|hdd_01_ide_channel=0:0', 'Hard disks|hdd_01_fn=' + disk]
    run = [sys.executable, X86BOX + '/harness/ecrun.py', '--tree', TREE, '--serve', vm]
    for c in cfg:
        run += ['--cfg', c]
    # The emulator outlives ecrun.py and holds its output open: no pipes here.
    subprocess.run(run + ['step 10'], check=True, stdout=subprocess.DEVNULL)
    s = socket.socket(socket.AF_UNIX)
    s.settimeout(100)
    # A relative path, as the name of a socket is limited to 107 characters.
    s.connect(os.path.relpath(vm + '/s'))
    f = s.makefile('rwb')

    def ask(cmd):
        f.write(cmd.encode() + b'\n')
        f.flush()
        return json.loads(f.readline())
    try:
        for n in scenes:
            r = ask('wait mem 90000 %s %02x' % (FLAG, n + 128))
            ask('step 60')
            ask('screenshot %s/E%d.png' % (OUT, n))
            if not r.get('matched'):
                at = []
                for _ in range(6):
                    ask('step 7')
                    at.append(ask('regs'))
                open('%s/hang%d.json' % (OUT, n), 'w').write(json.dumps(at, indent=1))
                return ['%d HANGS or fails to start, see hang%d.json' % (n, n)]
            ask('memw %s 00' % FLAG)
        ask('step 1000')
        if mode == b'S':        # until the checksums of the last scene are there
            for _ in range(20):
                ask('step 1000')
    finally:
        try:
            ask('quit')
        except (OSError, ValueError):
            pass
    log = subprocess.run(['mtype', '-i', img, '::SCENE.LOG'], capture_output=True).stdout
    os.remove(disk)
    if os.environ.get('VERBOSE'):
        print('scenes', scenes, '%.0f s' % (time.time() - start))
    return log.decode('cp437').split('\r\n')[:-1]


def indexes(n, palette):
    pic = np.array(Image.open('%s/E%d.png' % (OUT, n)).convert('RGB'))
    key = pic.astype(int) @ np.array([65536, 256, 1])
    idx = np.full(key.shape, 255)
    for i, k in enumerate(palette):
        idx[key == k] = i
    return pic, idx


def far(a, b):
    """The pixels of a that b has not, not even next to them."""
    found = a == 0
    edge = np.pad(b, 1)
    for y in range(3):
        for x in range(3):
            found |= a == edge[y:y + a.shape[0], x:x + a.shape[1]]
    return ~found


def vga_log(n):
    text = open(OUT + '/ref/SCENE.LOG', newline='').read()
    return [l for l in text.split('\r\n') if l.startswith('%d ' % n)]


def compare(n, palette):
    planes = np.unpackbits(np.fromfile('%s/ref/V%d.RAW' % (OUT, n), dtype=np.uint8)).reshape(-1, 4, 640)
    vga = planes[:, 0] * 8 + planes[:, 1] * 4 + planes[:, 2] * 2 + planes[:, 3]
    colors = list(range(16))    # the numbers in the RAM stay, the colours change
    for i, c in PALETTES.get(n, {}).items():
        colors[i] = c
    vga = np.choose(vga, colors).astype(np.uint8)
    pic, ec = indexes(n, palette)
    if ec.shape != vga.shape:
        return -1
    rgb = np.array([[c >> 16, c >> 8 & 255, c & 255] for c in VGA], np.uint8)
    diff = np.zeros(pic.shape, np.uint8)
    bad = ec != vga
    if n in NEAR:
        bad = far(ec, vga) | far(vga, ec)
    if n == CLIPPED:
        want = np.zeros_like(ec[:, 320:])
        for x0, y0, x1, y1 in WINDOWS:
            want[y0:y1 + 1, x0 - 320:x1 - 319] = ec[y0:y1 + 1, x0 - 320:x1 - 319]
        bad[:, 320:] |= ec[:, 320:] != want
    diff[bad] = (255, 255, 0)
    diff[bad & (ec == 0)] = (255, 0, 0)
    diff[bad & (vga == 0)] = (0, 255, 0)
    Image.fromarray(np.hstack([rgb[vga & 15], pic, diff])).save('%s/cmp%d.png' % (OUT, n))
    return int(bad.sum())


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--accept', action='store_true')
    ap.add_argument('--sums', action='store_true', help='log checksums of the screen, for real.py')
    ap.add_argument('--bgi', default=HERE + '/../build/EC1834.BGI')
    ap.add_argument('scene', nargs='*', type=int)
    a = ap.parse_args()
    dosbox()
    want = set(a.scene or range(len(NAMES))) | {0}      # 0 gives the colours
    groups = [[n for n in g if n in want] for g in GROUPS]
    jobs = [(i, g, os.path.abspath(a.bgi), b'S' if a.sums else b'E') for i, g in enumerate(groups) if g]
    for n in want:
        if os.path.exists('%s/E%d.png' % (OUT, n)):
            os.remove('%s/E%d.png' % (OUT, n))
    with ThreadPoolExecutor(len(jobs)) as pool:
        log = [line for lines in pool.map(emulate, jobs) for line in lines]
    open(OUT + '/log.txt', 'w').write('\n'.join(log) + '\n')

    pic = np.array(Image.open(OUT + '/E0.png').convert('RGB')).astype(int) @ np.array([65536, 256, 1])
    palette = [pic[50, i * 40 + 20] for i in range(16)]
    if len(set(palette)) != 16:
        print('the colour bars do not show 16 different colours')
    path = HERE + '/expected.json'
    expected = json.load(open(path)) if os.path.exists(path) else {}
    failed = 0
    for n in sorted(want & set(LOGS)):
        got = [l.split(' ', 1)[1] for l in log if l.startswith('%d ' % n) and 'max 639,479,15' not in l]
        ok = got == [LOGS[n]]
        failed += not ok
        print('%2d %-20s %10s  %s' % (n, NAMES[n], 'ok' if ok else 'WRONG', '; '.join(got)))
    for n in sorted(want - set(NO_VGA)):
        got = compare(n, palette) if os.path.exists('%s/E%d.png' % (OUT, n)) else -2
        notes = [l.split(' ', 1)[1] for l in log if l.startswith('%d ' % n) and 'max 639,479,15' not in l]
        if n in SAME_LOG:
            if [l for l in log if l.startswith('%d ' % n)] != vga_log(n):
                failed += 1
                notes.append('MESSAGES differ from VGA')
            elif n in (19, 27, 29):
                notes = []      # too many
        old = expected.get(str(n))
        size = {-1: 'wrong size', -2: 'no picture'}.get(got, got)
        bad = old is not None and (got < 0 <= old or got > old >= 0)
        verdict = 'WORSE than %s' % old if bad else 'ok' if got == 0 else 'differs'
        failed += bad
        print('%2d %-20s %10s  %-18s %s' % (n, NAMES[n], size, verdict, '; '.join(notes)))
        expected[str(n)] = got
    for l in log:
        if l.startswith('%d time' % TIMING):
            us, what = l.split(' ', 2)[2].split(' us ')
            print('   %-22s %8.1f ms' % (what, int(us) / 1000))
    if a.accept:
        json.dump(expected, open(path, 'w'), indent=1)
    return failed > 0


if __name__ == '__main__':
    sys.exit(main())
