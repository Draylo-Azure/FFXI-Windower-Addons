#!/bin/sh
# MinGW-w64, 32-bit
i686-w64-mingw32-g++ -std=c++17 -O2 -msse2 -mfpmath=sse -Wall -Wextra -shared -static -s -o ../libs/_MiniPath2.dll MiniPath.cpp
