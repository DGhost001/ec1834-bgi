# BGI driver for the EC 1834 COL

16 colours, for Turbo Pascal and Turbo C. `VE89.SYS` must be loaded: the
driver uses its video mode 8.

    ./build.sh          # needs nasm and python3, writes build/EC1834.BGI
    ./test/run.py       # draws test scenes and compares them with VGA
    ./test/run.py 1 18  # only these scenes
    ./test/run.py --accept   # store the results as the new expected ones

In a program: `gd := InstallUserDriver('EC1834', nil)`, with EC1834.BGI in
the path given to `InitGraph`.

The test needs 86Box with the EC 1834, its harness and hard disk image,
DOSBox and Turbo Pascal 7; `test/run.py --help` names the paths. The pictures
are in `build/test/cmpN.png`: VGA, EC 1834, difference.

`BGI.txt` is Borland's driver manual. What is left to do: `TODO.md`.
