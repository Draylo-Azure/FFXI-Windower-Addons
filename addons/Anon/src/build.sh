#!/bin/sh
# MinGW-w64, 32-bit
i686-w64-mingw32-g++ -std=c++17 -O2 -Wall -Wextra -shared -static -s -I SceneHook -o ../libs/_AnonNames7.dll AnonNames.cpp
i686-w64-mingw32-g++ -std=c++17 -O3 -msse2 -mfpmath=sse -Wall -Wextra -shared -static -s -o ../libs/_AnonLook3.dll AnonLook.cpp
i686-w64-mingw32-g++ -std=c++17 -O2 -Wall -Wextra -shared -static -s -o ../libs/_AnonTitle2.dll AnonTitle.cpp
i686-w64-mingw32-g++ -std=c++17 -O2 -Wall -Wextra -shared -static -s -I SceneHook -o ../libs/_AnonList5.dll AnonList.cpp
