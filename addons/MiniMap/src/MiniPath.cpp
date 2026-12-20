// _MiniPath2.dll - MiniMap's route finder (see walkpath.h). Reads MiniMap's nav\<zone>.nav files; it never touches the running game.
//   open(file) -> nothing, or why not
//   spots(x, y) -> the ground at that spot, one per floor: "x,y,z;x,y,z" ("" for none)
//   route(x1, y1, z1, x2, y2, z2) -> "x,y,z;x,y,z;..." the corners of the walk, or "" and why not
//   avoid(x, y, z, r) -> how many pieces of ground near there routes keep off from now on; clear_avoid()
// Spots are Windower's (x east, y north, z height). By Draylo, BSD 3-Clause; the ground is LandSandBoat's navmeshes (GPL-2).
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include "walkpath.h"
#include <cstdlib>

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
walkpath::Walk g_walk;

char const* text(lua_State* L, int i) { char const* s = L_.gettop(L) >= i ? L_.tolstring(L, i, nullptr) : nullptr; return s ? s : ""; }
float num(lua_State* L, int i) { return float(std::atof(text(L, i))); }
std::string points(std::vector<walkpath::P3> const& v) {
    std::string s; char b[64];
    for (auto const& p : v) { std::snprintf(b, sizeof b, "%s%.1f,%.1f,%.1f", s.empty() ? "" : ";", p.x, p.y, p.z); s += b; }
    return s;
}
int ALIGN __cdecl lua_open(lua_State* L) {
    char const* why = nullptr;
    try { if (!g_walk.open(text(L, 1))) why = g_walk.error.c_str(); } catch (...) { why = "out of memory"; }
    if (!why) return 0;
    L_.pushstring(L, why); return 1;
}
int ALIGN __cdecl lua_spots(lua_State* L) {
    std::string s;
    try { if (g_walk.loaded()) s = points(g_walk.spots(num(L, 1), num(L, 2))); } catch (...) { s.clear(); }
    L_.pushstring(L, s.c_str()); return 1;
}
int ALIGN __cdecl lua_avoid(lua_State* L) {
    char b[16]; int n = 0;
    try { n = g_walk.avoid(num(L, 1), num(L, 2), num(L, 3), num(L, 4)); } catch (...) {}
    std::snprintf(b, sizeof b, "%d", n); L_.pushstring(L, b); return 1;
}
int ALIGN __cdecl lua_clear_avoid(lua_State*) { g_walk.clear_avoid(); return 0; }
int ALIGN __cdecl lua_route(lua_State* L) {
    std::string s, why;
    try { s = points(g_walk.route({num(L, 1), num(L, 2), num(L, 3)}, {num(L, 4), num(L, 5), num(L, 6)}, why)); } catch (...) { s.clear(); why = "out of memory"; }
    L_.pushstring(L, s.c_str()); L_.pushstring(L, why.c_str()); return 2;
}
}
extern "C" __declspec(dllexport) int ALIGN __cdecl luaopen__MiniPath2(lua_State* L) {
    for (char const* host : {"LuaCore.dll", "lua51.dll", "lua5.1.dll"}) {
        HMODULE const m = GetModuleHandleA(host);
        if (!m) continue;
#define BIND(f) L_.f = reinterpret_cast<decltype(L_.f)>(reinterpret_cast<void*>(GetProcAddress(m, "lua_" #f)))
        BIND(createtable); BIND(pushcclosure); BIND(setfield); BIND(pushstring); BIND(gettop); BIND(tolstring);
#undef BIND
        if (!L_.createtable || !L_.pushcclosure || !L_.setfield || !L_.pushstring || !L_.gettop || !L_.tolstring) continue;
        L_.createtable(L, 0, 5);
        L_.pushcclosure(L, lua_open, 0); L_.setfield(L, -2, "open");
        L_.pushcclosure(L, lua_spots, 0); L_.setfield(L, -2, "spots");
        L_.pushcclosure(L, lua_route, 0); L_.setfield(L, -2, "route");
        L_.pushcclosure(L, lua_avoid, 0); L_.setfield(L, -2, "avoid");
        L_.pushcclosure(L, lua_clear_avoid, 0); L_.setfield(L, -2, "clear_avoid");
        return 1;
    }
    return 0;
}
BOOL WINAPI DllMain(HINSTANCE, DWORD, LPVOID) { return TRUE; }
