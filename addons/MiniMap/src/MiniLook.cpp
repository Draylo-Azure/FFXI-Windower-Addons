// _MiniLook2.dll - the monsters MiniMap draws itself (a pet that DressUpPlus shows as one). Reads the game's model files, draws, writes a picture file; it never
// touches the running game. From DressUpPlus (Draylo), BSD 3-Clause, with the loops added.
//   open(folder) -> nothing, or why not      draw(file, numbers) -> nothing, or why not      forget()
//   what(model) -> what is in that monster's file (see lookdraw.h)      fits(model, move) -> "2", "1", "0" or "-1" (see there)
//   index(how many) -> reads that many moves; "more" or "done"      find(model) -> the moves made for that body, after the index: "12:0.4 ..."
//   loop(model, 1 stands 2 fights 3 runs) -> how long one round takes, in hundredths of a second, or "": it can't.  draw's move for it: 1000000 + that number
//   ploop(race, 3 runs) -> how long a person's run takes (hundredths of a second), or "".  draw a person with move 1000000 + 3 to run
//   steps(model, move or -1 - swing) -> what the body does: "start:length:motion ..." in hundredths of a second
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include "lookdraw.h"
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

char const* text(lua_State* L, int i) { char const* s = L_.gettop(L) >= i ? L_.tolstring(L, i, nullptr) : nullptr; return s ? s : ""; }
int answer(lua_State* L, char const* why) { if (!why || !*why) return 0; L_.pushstring(L, why); return 1; }

int ALIGN __cdecl lua_open(lua_State* L) {
    char const* why = nullptr;
    try { if (!g_drawer.open(text(L, 1))) why = g_drawer.error.c_str(); } catch (...) { why = "out of memory"; }
    return answer(L, why);
}
// numbers: race face head body hands legs feet main kind sub kind ranged fighting turn(hundredths) width height back glow (colours, 0xRRGGBB) monster (0: none, else its number + 1) tilt(hundredths), and if you like: a move (see steps) and when (thousandths)
int ALIGN __cdecl lua_draw(lua_State* L) {
    char const* why = nullptr;
    try {
        long n[22] {}; char const* s = text(L, 2); int got = 0;
        for (; got < 22; ++got) { char* e = nullptr; n[got] = std::strtol(s, &e, 10); if (e == s) break; s = e; }
        for (int i = 1; i < 12; ++i) if (n[i] < 0 || n[i] > 4095) n[i] = 0;
        if (got < 20 || n[14] < 32 || n[14] > 1024 || n[15] < 32 || n[15] > 1024) return answer(L, "bad numbers");
        lookdraw::Look l; l.model = static_cast<int>(n[18]) - 1; l.play = static_cast<int>(n[20]); l.when = static_cast<float>(n[21]) / 1000;
        l.race = static_cast<int>(n[0]); if (n[1] >= 100) { l.hollow = true; n[1] -= 100; }        // (face + 100: helmets with nobody in them)
        l.face = static_cast<int>(n[1] > 31 ? 0 : n[1]);
        for (int i = 0; i < 5; ++i) l.piece[i] = static_cast<int>(n[2 + i]);
        l.main = static_cast<int>(n[7]); l.main_kind = static_cast<int>(n[8]); l.sub = static_cast<int>(n[9]); l.sub_kind = static_cast<int>(n[10]);
        l.ranged = static_cast<int>(n[11]); l.fight = n[12] != 0; l.turn = static_cast<float>(n[13]) / 100; l.tilt = static_cast<float>(n[19] < -157 ? -157 : n[19] > 157 ? 157 : n[19]) / 100; l.w = static_cast<int>(n[14]); l.h = static_cast<int>(n[15]);
        l.back = static_cast<std::uint32_t>(n[16]) & 0xFFFFFF; l.glow = static_cast<std::uint32_t>(n[17]) & 0xFFFFFF;
        lookdraw::Bytes px;
        if (!g_drawer.draw(l, px)) why = g_drawer.error.c_str();
        else if (!lookdraw::save(text(L, 1), l.w, l.h, px)) why = "the picture couldn't be written";
    } catch (...) { g_drawer.forget(); why = "out of memory"; }
    return answer(L, why);
}
int ALIGN __cdecl lua_what(lua_State* L) {
    std::string s;
    try { s = g_drawer.what(std::atoi(text(L, 1))); } catch (...) { s.clear(); }
    L_.pushstring(L, s.c_str()); return 1;
}
int ALIGN __cdecl lua_fits(lua_State* L) {
    int n = -1;
    try { n = g_drawer.fits(std::atoi(text(L, 1)), std::atoi(text(L, 2))); } catch (...) { n = -1; }
    L_.pushstring(L, n == 2 ? "2" : n == 1 ? "1" : n == 0 ? "0" : "-1"); return 1;
}
int ALIGN __cdecl lua_index(lua_State* L) {
    bool more = false;
    try { more = g_drawer.index(std::atoi(text(L, 1))); } catch (...) {}
    L_.pushstring(L, more ? "more" : "done"); return 1;
}
int ALIGN __cdecl lua_find(lua_State* L) {
    std::string s;
    try { s = g_drawer.find(std::atoi(text(L, 1))); } catch (...) { s.clear(); }
    L_.pushstring(L, s.c_str()); return 1;
}
int ALIGN __cdecl lua_steps(lua_State* L) {
    std::string s;
    try { for (auto const& k : g_drawer.steps(std::atoi(text(L, 1)), std::atoi(text(L, 2)))) s += (s.empty() ? "" : " ") + std::to_string(static_cast<int>(k.from * 100)) + ":" + std::to_string(static_cast<int>(k.length * 100)) + ":" + k.name; } catch (...) { s.clear(); }
    L_.pushstring(L, s.c_str()); return 1;
}
int ALIGN __cdecl lua_measure(lua_State* L) {          // "tall reach", in hundredths of a yalm, or ""
    std::string s; float t = 0, r = 0;
    try { if (g_drawer.measure(std::atoi(text(L, 1)), t, r)) s = std::to_string(static_cast<int>(t * 100)) + " " + std::to_string(static_cast<int>(r * 100)); } catch (...) { s.clear(); }
    L_.pushstring(L, s.c_str()); return 1;
}
int ALIGN __cdecl lua_loop(lua_State* L) {
    std::string s; float t = 0;
    try { if (!g_drawer.loop(std::atoi(text(L, 1)), std::atoi(text(L, 2)), t).empty()) s = std::to_string(static_cast<int>(t * 100)); } catch (...) { s.clear(); }
    L_.pushstring(L, s.c_str()); return 1;
}
int ALIGN __cdecl lua_ploop(lua_State* L) {
    std::string s; float t = 0; int const r = std::atoi(text(L, 1));
    try { if (r >= 1 && r <= 8 && !g_drawer.loop_at(g_drawer.where(lookdraw::Drawer::head(r) - 39), std::atoi(text(L, 2)), t).empty()) s = std::to_string(static_cast<int>(t * 100)); } catch (...) { s.clear(); }
    L_.pushstring(L, s.c_str()); return 1;
}
int ALIGN __cdecl lua_forget(lua_State*) { g_drawer.forget(); return 0; }
}
extern "C" __declspec(dllexport) int ALIGN __cdecl luaopen__MiniLook2(lua_State* L) {
    for (char const* host : {"LuaCore.dll", "lua51.dll", "lua5.1.dll"}) {
        HMODULE const m = GetModuleHandleA(host);
        if (!m) continue;
#define BIND(f) L_.f = reinterpret_cast<decltype(L_.f)>(reinterpret_cast<void*>(GetProcAddress(m, "lua_" #f)))
        BIND(createtable); BIND(pushcclosure); BIND(setfield); BIND(pushstring); BIND(gettop); BIND(tolstring);
#undef BIND
        if (!L_.createtable || !L_.pushcclosure || !L_.setfield || !L_.pushstring || !L_.gettop || !L_.tolstring) continue;
        L_.createtable(L, 0, 11);
        L_.pushcclosure(L, lua_loop, 0); L_.setfield(L, -2, "loop");
        L_.pushcclosure(L, lua_ploop, 0); L_.setfield(L, -2, "ploop");
        L_.pushcclosure(L, lua_open, 0); L_.setfield(L, -2, "open");
        L_.pushcclosure(L, lua_draw, 0); L_.setfield(L, -2, "draw");
        L_.pushcclosure(L, lua_forget, 0); L_.setfield(L, -2, "forget");
        L_.pushcclosure(L, lua_what, 0); L_.setfield(L, -2, "what");
        L_.pushcclosure(L, lua_fits, 0); L_.setfield(L, -2, "fits");
        L_.pushcclosure(L, lua_index, 0); L_.setfield(L, -2, "index");
        L_.pushcclosure(L, lua_find, 0); L_.setfield(L, -2, "find");
        L_.pushcclosure(L, lua_steps, 0); L_.setfield(L, -2, "steps");
        L_.pushcclosure(L, lua_measure, 0); L_.setfield(L, -2, "measure");
        return 1;
    }
    return 0;
}
BOOL WINAPI DllMain(HINSTANCE, DWORD, LPVOID) { return TRUE; }
