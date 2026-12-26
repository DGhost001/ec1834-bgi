#!/bin/sh
# build.sh: assemble the driver, build/EC1834.BGI is the result
set -e
cd "$(dirname "$0")"
mkdir -p build
nasm -w+error main.asm -o build/ec1834.bin
python3 mkbgi.py build/ec1834.bin build/EC1834.BGI EC1834
ls -l build/EC1834.BGI
