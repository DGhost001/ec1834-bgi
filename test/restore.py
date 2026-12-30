#!/usr/bin/env python3
"""restore.py BGI...: are the BIOS's colours back after CloseGraph?

Runs scene 25, which changes the palette, in 86Box with each driver at the
same time, and lists the colours of the text screen after it. Needs a run of
run.py before, for SCENE.EXE. Black must be 000000, not another colour."""
import json
import os
import shutil
import socket
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

from PIL import Image

import run

SCENE = 25


def check(job):
    number, bgi = job
    vm = '%s/restore%d' % (run.OUT, number)
    shutil.rmtree(vm, ignore_errors=True)
    os.makedirs(vm)
    disk = vm + '/hd.img'
    img = disk + run.PARTITION
    subprocess.run(['cp', '--reflink=auto', run.X86BOX + '/disks/dcp-hd.img', disk], check=True)
    auto = subprocess.run(['mtype', '-i', img, '::AUTOEXEC.BAT'], capture_output=True, check=True).stdout
    open(vm + '/AUTOEXEC.BAT', 'wb').write(auto.rstrip(b'\x1a\r\n') + b'\r\nSCENE E %d\r\n' % SCENE)
    subprocess.run(['mcopy', '-o', '-i', img, vm + '/AUTOEXEC.BAT', run.OUT + '/ref/SCENE.EXE',
                    run.OUT + '/ref/TRIP.CHR', '::'], check=True)
    subprocess.run(['mcopy', '-o', '-i', img, bgi, '::EC1834.BGI'], check=True)
    cmd = [sys.executable, run.X86BOX + '/harness/ecrun.py', '--tree', run.TREE, '--serve', vm]
    for c in ('Storage controllers|hdc=xtide', 'Hard disks|hdd_01_parameters=17, 4, 940, 0, ide',
              'Hard disks|hdd_01_ide_channel=0:0', 'Hard disks|hdd_01_fn=' + disk):
        cmd += ['--cfg', c]
    subprocess.run(cmd + ['step 10'], check=True, stdout=subprocess.DEVNULL)
    s = socket.socket(socket.AF_UNIX)
    s.settimeout(100)
    s.connect(os.path.relpath(vm + '/s'))
    f = s.makefile('rwb')

    def ask(text):
        f.write(text.encode() + b'\n')
        f.flush()
        return json.loads(f.readline())
    try:
        drawn = ask('wait mem 90000 %s %02x' % (run.FLAG, SCENE + 128)).get('matched')
        ask('memw %s 00' % run.FLAG)
        ask('step 3000')
        ask('screenshot %s/after.png' % vm)
    finally:
        ask('quit')
        os.remove(disk)
    pic = Image.open(vm + '/after.png').convert('RGB')
    found = sorted(pic.getcolors(1 << 20), reverse=True)
    return '%s: drawn %s, %dx%d, %s' % (bgi, bool(drawn), *pic.size,
                                        ' '.join('%02x%02x%02x:%d' % (*c, n) for n, c in found[:6]))


if __name__ == '__main__':
    with ThreadPoolExecutor() as pool:
        for line in pool.map(check, enumerate(sys.argv[1:])):
            print(line)
