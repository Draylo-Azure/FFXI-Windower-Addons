// _AnonLook3.dll - the picture of your character in the look window. Reads the game's model files, draws, writes a picture file;
// it never touches the running game. Part of Anon (Draylo), BSD 3-Clause.
//   open(folder) -> nothing, or why not      draw(file, numbers) -> nothing, or why not      forget()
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
// numbers: race face head body hands legs feet main kind sub kind ranged fighting turn(hundredths) width height back glow (colours, 0xRRGGBB)
int ALIGN __cdecl lua_draw(lua_State* L) {
    char const* why = nullptr;
    try {
        long n[18] {}; char const* s = text(L, 2); int got = 0;
        for (; got < 18; ++got) { char* e = nullptr; n[got] = std::strtol(s, &e, 10); if (e == s) break; s = e; }
        for (int i = 1; i < 12; ++i) if (n[i] < 0 || n[i] > 4095) n[i] = 0;
        if (got < 18 || n[14] < 32 || n[14] > 1024 || n[15] < 32 || n[15] > 1024) return answer(L, "bad numbers");
        lookdraw::Look l;
        l.race = static_cast<int>(n[0]); if (n[1] >= 100) { l.hollow = true; n[1] -= 100; }        // (face + 100: helmets with nobody in them)
        l.face = static_cast<int>(n[1] > 31 ? 0 : n[1]);
        for (int i = 0; i < 5; ++i) l.piece[i] = static_cast<int>(n[2 + i]);
        l.main = static_cast<int>(n[7]); l.main_kind = static_cast<int>(n[8]); l.sub = static_cast<int>(n[9]); l.sub_kind = static_cast<int>(n[10]);
        l.ranged = static_cast<int>(n[11]); l.fight = n[12] != 0; l.turn = static_cast<float>(n[13]) / 100; l.w = static_cast<int>(n[14]); l.h = static_cast<int>(n[15]);
        l.back = static_cast<std::uint32_t>(n[16]) & 0xFFFFFF; l.glow = static_cast<std::uint32_t>(n[17]) & 0xFFFFFF;
        lookdraw::Bytes px;
        if (!g_drawer.draw(l, px)) why = g_drawer.error.c_str();
        else if (!lookdraw::save(text(L, 1), l.w, l.h, px)) why = "the picture couldn't be written";
    } catch (...) { g_drawer.forget(); why = "out of memory"; }
    return answer(L, why);
}
int ALIGN __cdecl lua_forget(lua_State*) { g_drawer.forget(); return 0; }
}
extern "C" __declspec(dllexport) int ALIGN __cdecl luaopen__AnonLook3(lua_State* L) {
    for (char const* host : {"LuaCore.dll", "lua51.dll", "lua5.1.dll"}) {
        HMODULE const m = GetModuleHandleA(host);
        if (!m) continue;
#define BIND(f) L_.f = reinterpret_cast<decltype(L_.f)>(reinterpret_cast<void*>(GetProcAddress(m, "lua_" #f)))
        BIND(createtable); BIND(pushcclosure); BIND(setfield); BIND(pushstring); BIND(gettop); BIND(tolstring);
#undef BIND
        if (!L_.createtable || !L_.pushcclosure || !L_.setfield || !L_.pushstring || !L_.gettop || !L_.tolstring) continue;
        L_.createtable(L, 0, 3);
        L_.pushcclosure(L, lua_open, 0); L_.setfield(L, -2, "open");
        L_.pushcclosure(L, lua_draw, 0); L_.setfield(L, -2, "draw");
        L_.pushcclosure(L, lua_forget, 0); L_.setfield(L, -2, "forget");
        return 1;
    }
    return 0;
}
BOOL WINAPI DllMain(HINSTANCE, DWORD, LPVOID) { return TRUE; }
