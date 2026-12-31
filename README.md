# BGI driver for the EC 1834 COL

16 colours, for Turbo Pascal and Turbo C. `VE89.SYS` must be loaded: the
driver uses its video mode 8.

| Mode | Resolution | Pages |
|---|---|---|
| 0 | 640x480 | 1 |
| 1 | 640x350 | 2 |
| 2 | 640x400 | 2 |

Without VE89.SYS `InitGraph` fails; `GraphResult` is then 254 in Turbo Pascal.

    ./build.sh          # needs nasm and python3, writes build/EC1834.BGI
    ./test/run.py       # draws test scenes and compares them with VGA
    ./test/run.py 1 18  # only these scenes
    ./test/run.py --accept   # store the results as the new expected ones
    ./test/run.py --sums && ./test/real.py   # on the real machine, by COM1

In a program: `gd := InstallUserDriver('EC1834', nil)`, with EC1834.BGI in
the path given to `InitGraph`.

The test needs 86Box with the EC 1834, its harness and hard disk image,
DOSBox and Turbo Pascal 7; `test/run.py --help` names the paths. The pictures
are in `build/test/cmpN.png`: VGA, EC 1834, difference.

The driver interface is described in Borland's BGI Driver Toolkit (`BGI.txt`),
which is not part of this repository. What is left to do: `TODO.md`.
