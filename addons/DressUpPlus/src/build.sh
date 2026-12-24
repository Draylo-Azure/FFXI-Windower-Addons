#!/bin/sh
# MinGW-w64, 32-bit
i686-w64-mingw32-g++ -std=c++17 -O3 -msse2 -mfpmath=sse -Wall -Wextra -shared -static -s -o ../libs/_DressLook14.dll DressLook.cpp
i686-w64-mingw32-g++ -std=c++17 -O2 -Wall -Wextra -shared -static -s -o ../libs/_DressMem5.dll DressMem.cpp
i686-w64-mingw32-g++ -std=c++17 -O2 -msse2 -mfpmath=sse -Wall -Wextra -shared -static -s -o ../libs/_DressScan.dll DressScan.cpp
i686-w64-mingw32-g++ -std=c++17 -O2 -Wall -Wextra -shared -static -s -o ../libs/_DressCast15.dll DressCast.cpp
i686-w64-mingw32-g++ -std=c++17 -O2 -Wall -Wextra -shared -static -s -o ../libs/_DressName.dll DressName.cpp
i686-w64-mingw32-g++ -std=c++17 -O2 -msse2 -mfpmath=sse -mstackrealign -w -shared -static -s -Iatrac3 -o ../libs/_DressSound.dll DressSound.cpp atrac3/*.cpp
