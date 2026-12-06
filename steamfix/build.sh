#!/bin/bash
# Rebuilds winmm.dll from source. Needs the mingw-w64 cross compiler:
#   brew install mingw-w64
# The prebuilt winmm.dll in this folder was produced by exactly this command.
set -euo pipefail
cd "$(dirname "$0")"
x86_64-w64-mingw32-gcc -O2 -shared -nostdlib -ffreestanding -fno-builtin \
  -fno-tree-loop-distribute-patterns -Wall \
  -Wl,--entry,DllMain -Wl,--enable-stdcall-fixup \
  -o winmm.dll winmm_proxy.c winmm_proxy.def -lkernel32
shasum -a 256 winmm.dll
