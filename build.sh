#!/bin/sh
# Builds v11-easel.dll (32-bit, MinGW-w64)
set -e; cd "$(dirname "$0")"
mkdir -p out
i686-w64-mingw32-g++ -std=c++17 -O2 -m32 -shared -Wall -Wextra -Isrc src/easel.cpp -o out/v11-easel.dll -s -static -static-libgcc -static-libstdc++ -lgdiplus -lgdi32 -lole32
ls -l out
