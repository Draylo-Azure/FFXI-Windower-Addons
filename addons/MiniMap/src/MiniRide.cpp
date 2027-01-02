// _MiniRide2.dll - people riding mounts and chocobos, sitting on chairs and fishing, drawn for MiniMap's map from the game's own model files. Reads files, draws, writes a picture file;
// it never touches the running game. (ridedraw.h says where the game keeps each thing.)   Draylo, BSD 3-Clause
//   open(folder) -> nothing, or why not        forget()
//   (mount: also a chocobo of any color, a chair, a rod; the numbers are in ridedraw.h)
//   loop(mount, "1 stands or 3 runs, race") -> how long one round takes, in hundredths of a second, or ""
//   room(mount, "race face head body hands legs feet") -> "across x z middle" in hundredths of a yalm: how wide the picture is, and where its middle is from the feet
//   lines(zone) -> what its file says of places in it: "name to x y(north) height wide tall deep turn low high;" in hundredths (turn: thousandths). Names: z a line to another
//                  zone (to: the one on the other side), _ a door, @ a lift (low, high: where it stops), f water to fish in
//   draw(file, "mount race face head body hands legs feet moving when(thousandths of the round) turn(hundredths, 0: facing you) tilt(hundredths) size") -> nothing, or why not
// Build: i686-w64-mingw32-g++ -std=c++17 -O3 -msse2 -mfpmath=sse -Wall -Wextra -shared -static -s -o ../libs/_MiniRide2.dll MiniRide.cpp
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include "ridedraw.h"
#include <cstdlib>

using lua_State = struct lua_State;
using lua_CFunction = int(__cdecl*)(lua_State*);
#define ALIGN __attribute__((force_align_arg_pointer))       // (the game is 32-bit: its stack isn't lined up for SSE)
namespace {
struct LuaApi {
    void(__cdecl* createtable)(lua_State*, int, int);
    void(__cdecl* pushcclosure)(lua_State*, lua_CFunction, int);
    void(__cdecl* setfield)(lua_State*, int, char const*);
    void(__cdecl* pushstring)(lua_State*, char const*);
    int(__cdecl* gettop)(lua_State*);
    char const*(__cdecl* tolstring)(lua_State*, int, std::size_t*);
} L_ {};
lookdraw::Drawer g_drawer;
ridedraw::Ride g_ride(g_drawer);

char const* text(lua_State* L, int i) { char const* s = L_.gettop(L) >= i ? L_.tolstring(L, i, nullptr) : nullptr; return s ? s : ""; }
int answer(lua_State* L, char const* why) { if (!why || !*why) return 0; L_.pushstring(L, why); return 1; }
int numbers(char const* s, long* n, int most) { int got = 0; for (; got < most; ++got) { char* e = nullptr; n[got] = std::strtol(s, &e, 10); if (e == s) break; s = e; } return got; }
bool rider(long const* n, ridedraw::Rider& r) {
    if (n[0] < 1 || n[0] > 8) return false;
    r.race = static_cast<int>(n[0]); r.hollow = n[1] >= 100; long const f = n[1] % 100; r.face = static_cast<int>(f < 0 || f > 31 ? 0 : f);
    for (int i = 0; i < 5; ++i) r.piece[i] = static_cast<int>(n[2 + i] < 0 || n[2 + i] > 4095 ? 0 : n[2 + i]);
    return true;
}
int ALIGN __cdecl lua_open(lua_State* L) {
    char const* why = nullptr;
    try { g_ride.forget(); if (!g_drawer.open(text(L, 1))) why = g_drawer.error.c_str(); } catch (...) { why = "out of memory"; }
    return answer(L, why);
}
int ALIGN __cdecl lua_draw(lua_State* L) {
    char const* why = nullptr;
    try {
        long n[13] {}; ridedraw::Rider r; lookdraw::Bytes px;
        if (numbers(text(L, 2), n, 13) < 13 || n[0] < 0 || n[0] > 4999 || n[12] < 32 || n[12] > 512 || !rider(n + 1, r)) return answer(L, "bad numbers");
        float const when = static_cast<float>(n[9] < 0 ? 0 : n[9] > 1000 ? 1000 : n[9]) / 1000;
        if (!g_ride.draw(static_cast<int>(n[0]), r, n[8] != 0, when, static_cast<float>(n[10]) / 100, static_cast<float>(n[11] < 0 ? 0 : n[11] > 150 ? 150 : n[11]) / 100, static_cast<int>(n[12]), px)) why = g_ride.error.c_str();
        else if (!lookdraw::save(text(L, 1), static_cast<int>(n[12]), static_cast<int>(n[12]), px)) why = "the picture couldn't be written";
    } catch (...) { g_drawer.forget(); why = "out of memory"; }
    return answer(L, why);
}
int ALIGN __cdecl lua_loop(lua_State* L) {
    std::string s; float t = 0;
    long n[2] {1, 1}; numbers(text(L, 2), n, 2);
    try { if (!g_ride.loop(std::atoi(text(L, 1)), static_cast<int>(n[0]), t, n[1] >= 1 && n[1] <= 8 ? static_cast<int>(n[1]) : 1).empty()) s = std::to_string(static_cast<int>(t * 100)); } catch (...) { s.clear(); }
    L_.pushstring(L, s.c_str()); return 1;
}
int ALIGN __cdecl lua_room(lua_State* L) {
    std::string s;
    try {
        long n[7] {}; ridedraw::Rider r;
        if (numbers(text(L, 2), n, 7) == 7 && rider(n, r)) {
            auto const f = g_ride.frame(std::atoi(text(L, 1)), r);
            if (f.y1 > f.y0) for (float v : {ridedraw::Ride::span(f, 0.35f), f.x, f.z, (f.y0 + f.y1) / 2}) s += (s.empty() ? "" : " ") + std::to_string(static_cast<int>(v * 100));
        }
    } catch (...) { g_drawer.forget(); s.clear(); }
    L_.pushstring(L, s.c_str()); return 1;
}
int ALIGN __cdecl lua_lines(lua_State* L) {
    std::string s;
    try {
        int const z = std::atoi(text(L, 1)); std::string const p = z < 1 || z > 1200 ? std::string() : g_drawer.where(z < 256 ? 100 + z : 83891 + z - 256);
        FILE* h = p.empty() ? nullptr : std::fopen((g_drawer.root() + p).c_str(), "rb");
        if (h) {
            long at = 0; unsigned char b[16];
            for (int n = 0; n < 20000 && std::fseek(h, at, SEEK_SET) == 0 && std::fread(b, 1, 16, h) == 16; ++n) {
                std::uint32_t w; std::memcpy(&w, b + 4, 4); long const size = static_cast<long>(w >> 7 & 0x7ffff) * 16;
                if (size < 16) break;
                if ((w & 0x7f) == 0x36 && size > 48) {
                    lookdraw::Bytes d(static_cast<std::size_t>(size - 16)); d.resize(std::fread(d.data(), 1, d.size(), h)); lookdraw::View const v {d.data(), d.size()};
                    if (d.size() > 32 && std::memcmp(d.data(), "RID", 3) == 0) {
                        std::size_t const e = v.u32(16); unsigned const c = v.u32(e);
                        for (unsigned i = 0; i < c && i < 2000; ++i) {
                            std::size_t const o = e + 16 + i * 64u; if (o + 64 > d.size()) break;
                            unsigned char const k = d[o + 36]; std::string const name = lookdraw::word(v, o + 36, 4), to = lookdraw::word(v, o + 40, 4);
                            if (!(k == '_' || k == '@' || k == 'f' || (k == 'z' && !to.empty())) || name.find_first_of(" ;") != std::string::npos) continue;
                            auto q = [&](std::size_t f) { return std::to_string(static_cast<int>(v.f(o + f) * 100)); };
                            auto lift = [&](std::size_t f) { return std::to_string(static_cast<int>(v.f(o + 4) * 100) + static_cast<int>(static_cast<std::int16_t>(v.u16(o + f))) * 100 / 256); };
                            s += name + " " + (to.empty() || to.find_first_of(" ;") != std::string::npos ? "-" : to) + " " + q(0) + " " + q(8) + " " + q(4) + " " + q(24) + " " + q(28) + " " + q(32) + " " + std::to_string(static_cast<int>(v.f(o + 16) * 1000)) + " " + lift(52) + " " + lift(54) + ";";
                        }
                    }
                }
                at += size;
            }
            std::fclose(h);
        }
    } catch (...) { s.clear(); }
    L_.pushstring(L, s.c_str()); return 1;
}
int ALIGN __cdecl lua_forget(lua_State*) { g_drawer.forget(); return 0; }
}
extern "C" __declspec(dllexport) int ALIGN __cdecl luaopen__MiniRide2(lua_State* L) {
    for (char const* host : {"LuaCore.dll", "lua51.dll", "lua5.1.dll"}) {
        HMODULE const m = GetModuleHandleA(host);
        if (!m) continue;
#define BIND(f) L_.f = reinterpret_cast<decltype(L_.f)>(reinterpret_cast<void*>(GetProcAddress(m, "lua_" #f)))
        BIND(createtable); BIND(pushcclosure); BIND(setfield); BIND(pushstring); BIND(gettop); BIND(tolstring);
#undef BIND
        if (!L_.createtable || !L_.pushcclosure || !L_.setfield || !L_.pushstring || !L_.gettop || !L_.tolstring) continue;
        L_.createtable(L, 0, 6);
        L_.pushcclosure(L, lua_lines, 0); L_.setfield(L, -2, "lines");
        L_.pushcclosure(L, lua_open, 0); L_.setfield(L, -2, "open");
        L_.pushcclosure(L, lua_draw, 0); L_.setfield(L, -2, "draw");
        L_.pushcclosure(L, lua_loop, 0); L_.setfield(L, -2, "loop");
        L_.pushcclosure(L, lua_room, 0); L_.setfield(L, -2, "room");
        L_.pushcclosure(L, lua_forget, 0); L_.setfield(L, -2, "forget");
        return 1;
    }
    return 0;
}
BOOL WINAPI DllMain(HINSTANCE, DWORD, LPVOID) { return TRUE; }
