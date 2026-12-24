// _DressScan.dll - only for finding out which moves belong to which monster (//dup scan), for DressUpPlus (Draylo), BSD 3-Clause.
// Reads the game's model and move files, a few each call, and writes what they have in one file: the motions, how many bones they're
// made for, and how the body stands in them. It never touches the running game.
//   start(game folder, file) -> nothing, or why not      step(milliseconds) -> "done", or how far it is in percent      stop()
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include "lookdraw.h"
#include <cstdlib>
#include <memory>

using lua_State = struct lua_State;
using lua_CFunction = int(__cdecl*)(lua_State*);
#define ALIGN __attribute__((force_align_arg_pointer))
namespace {
struct LuaApi {
    void(__cdecl* createtable)(lua_State*, int, int);
    void(__cdecl* pushcclosure)(lua_State*, lua_CFunction, int);
    void(__cdecl* setfield)(lua_State*, int, char const*);
    void(__cdecl* pushstring)(lua_State*, char const*);
    int(__cdecl* gettop)(lua_State*);
    char const*(__cdecl* tolstring)(lua_State*, int, std::size_t*);
} L_ {};
#include "scan.h"
std::unique_ptr<Scan> g_scan;
char const* text(lua_State* L, int i) { char const* s = L_.gettop(L) >= i ? L_.tolstring(L, i, nullptr) : nullptr; return s ? s : ""; }
int ALIGN __cdecl lua_start(lua_State* L) {
    std::string why;
    try { g_scan = std::make_unique<Scan>(); why = g_scan->start(text(L, 1), text(L, 2)); if (!why.empty()) g_scan.reset(); } catch (...) { g_scan.reset(); why = "out of memory"; }
    if (why.empty()) return 0;
    L_.pushstring(L, why.c_str()); return 1;
}
int ALIGN __cdecl lua_step(lua_State* L) {
    std::string r = "done";
    try {
        DWORD const until = GetTickCount() + static_cast<DWORD>(std::atoi(text(L, 1)));
        while (g_scan) { if (!g_scan->one()) { g_scan.reset(); break; } if (static_cast<int>(GetTickCount() - until) >= 0) break; }
        if (g_scan) r = std::to_string(g_scan->percent());
    } catch (...) { g_scan.reset(); r = "failed"; }
    L_.pushstring(L, r.c_str()); return 1;
}
int ALIGN __cdecl lua_stop(lua_State*) { g_scan.reset(); return 0; }
}
extern "C" __declspec(dllexport) int ALIGN __cdecl luaopen__DressScan(lua_State* L) {
    for (char const* host : {"LuaCore.dll", "lua51.dll", "lua5.1.dll"}) {
        HMODULE const m = GetModuleHandleA(host);
        if (!m) continue;
#define BIND(f) L_.f = reinterpret_cast<decltype(L_.f)>(reinterpret_cast<void*>(GetProcAddress(m, "lua_" #f)))
        BIND(createtable); BIND(pushcclosure); BIND(setfield); BIND(pushstring); BIND(gettop); BIND(tolstring);
#undef BIND
        if (!L_.createtable || !L_.pushcclosure || !L_.setfield || !L_.pushstring || !L_.gettop || !L_.tolstring) continue;
        L_.createtable(L, 0, 3);
        L_.pushcclosure(L, lua_start, 0); L_.setfield(L, -2, "start");
        L_.pushcclosure(L, lua_step, 0); L_.setfield(L, -2, "step");
        L_.pushcclosure(L, lua_stop, 0); L_.setfield(L, -2, "stop");
        return 1;
    }
    return 0;
}
BOOL WINAPI DllMain(HINSTANCE, DWORD, LPVOID) { return TRUE; }
