#!/bin/sh
# MSYS2 MinGW-w64 필요
export PATH=/c/msys64/mingw64/bin:$PATH
set -e
windres -c 65001 tiny_pad.rc tiny_pad_res.o
gcc tiny_pad.S tiny_pad_res.o -o tiny_pad.exe -nostdlib -mwindows -s -Wl,-e,start -lkernel32 -luser32 -lgdi32 -lcomdlg32
rm tiny_pad_res.o
