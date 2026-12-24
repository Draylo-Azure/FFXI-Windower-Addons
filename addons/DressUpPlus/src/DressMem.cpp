// _DressMem5.dll - looks at one character in the game's list, for DressUpPlus (Draylo), BSD 3-Clause: the model's size, what it's
// doing, and a dump for finding more. Nothing is hooked and no thread runs; the only things it ever writes are the model's size
// and the motions for standing, walking and running.
// How to find the list is from TargetRing (Copyright (c) 2026, Broguypal, BSD 3-Clause); what is where in a character is from
// Ashita's plugin headers (entity.h).
//   ready(index, id) -> is its body loaded, says the game: 'yes' | 'no' | nil, why
//   look(index, id) -> 'size hitbox status speed animations' | nil, why     size(index, id, value) -> nil | why     dump(index, id, file) -> nil | why     motion(index, id, slot, have, want) -> nil | why
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <initializer_list>

using lua_State = struct lua_State;
using lua_CFunction = int(__cdecl*)(lua_State*);
#define ALIGN __attribute__((force_align_arg_pointer))
namespace {
struct LuaApi {
    void(__cdecl* createtable)(lua_State*, int, int);
    void(__cdecl* pushcclosure)(lua_State*, lua_CFunction, int);
    void(__cdecl* setfield)(lua_State*, int, char const*);
    void(__cdecl* pushstring)(lua_State*, char const*);
    void(__cdecl* pushnil)(lua_State*);
    int(__cdecl* gettop)(lua_State*);
    double(__cdecl* tonumber)(lua_State*, int);
    char const*(__cdecl* tolstring)(lua_State*, int, std::size_t*);
} L_ {};
constexpr std::uintptr_t kIndex = 0x74, kId = 0x78, kSpeed = 0x98, kActor = 0xA0, kStatus = 0x170, kMoves = 0x190, kSize = 0x204, kHitbox = 0x208, kLength = 0x2AC;
std::uintptr_t g_list = 0;

bool can_read(std::uintptr_t at, std::size_t n) { return at > 0xFFFF && !IsBadReadPtr(reinterpret_cast<void const*>(at), n); }
template <class T> T get(std::uintptr_t at) { T v; std::memcpy(&v, reinterpret_cast<void const*>(at), sizeof v); return v; }

// mov edx,[esi+0xC] / mov eax,[edx+ebp] / mov eax,[eax*4+list]
std::uintptr_t find_list() {
    static unsigned char const pattern[] = {0x8B, 0x56, 0x0C, 0x8B, 0x04, 0x2A, 0x8B, 0x04, 0x85};
    auto const base = reinterpret_cast<std::uintptr_t>(GetModuleHandleA("FFXiMain.dll"));
    if (!base) return 0;
    auto const* nt = reinterpret_cast<IMAGE_NT_HEADERS32 const*>(base + reinterpret_cast<IMAGE_DOS_HEADER const*>(base)->e_lfanew);
    auto const* s = IMAGE_FIRST_SECTION(nt);
    for (unsigned i = 0; i < nt->FileHeader.NumberOfSections; ++i, ++s) {
        if (!(s->Characteristics & IMAGE_SCN_MEM_EXECUTE)) continue;
        std::uintptr_t const start = base + s->VirtualAddress; std::size_t const span = s->Misc.VirtualSize;
        if (span < 32 || !can_read(start, span)) continue;
        auto const* b = reinterpret_cast<unsigned char const*>(start);
        for (std::size_t o = 0; o + sizeof pattern + 4 <= span; ++o) if (b[o] == 0x8B && std::memcmp(b + o, pattern, sizeof pattern) == 0) {
            auto const list = static_cast<std::uintptr_t>(get<std::uint32_t>(start + o + sizeof pattern));
            return can_read(list, 0x900 * 4) ? list : 0;
        }
    }
    return 0;
}
// the character at that place, if it's really the one that's meant
std::uintptr_t who(lua_State* L, char const*& why) {
    auto const i = static_cast<std::uint32_t>(L_.tonumber(L, 1)), id = static_cast<std::uint32_t>(L_.tonumber(L, 2));
    if (!g_list) g_list = find_list();
    if (!g_list) { why = "the list of characters wasn't found (game updated?)"; return 0; }
    std::uintptr_t const e = i < 0x900 ? get<std::uint32_t>(g_list + i * 4) : 0;
    if (!e || !can_read(e, kLength)) { why = "not there"; return 0; }
    if ((get<std::uint32_t>(e + kIndex) & 0xFFFF) != i || get<std::uint32_t>(e + kId) != id) { why = "that's someone else (game updated?)"; return 0; }
    return e;
}
// the game's own question before it starts anything on somebody: is the body there, with all that belongs to it?
// sub esp,8 / push esi / push edi / mov edi,ecx / mov al,[edi+0x8A4] / ... / mov ecx,[edi+0x7E4]
using fn_loaded = bool(__attribute__((thiscall))*)(std::uintptr_t);
fn_loaded g_loaded = nullptr; bool g_asked = false;
fn_loaded find_loaded() {
    if (g_asked) return g_loaded;
    g_asked = true;
    static unsigned char const pattern[] = {0x83, 0xEC, 0x08, 0x56, 0x57, 0x8B, 0xF9, 0x8A, 0x87, 0xA4, 0x08, 0x00, 0x00, 0x84, 0xC0, 0x74, 0x08, 0x5F, 0x32, 0xC0, 0x5E, 0x83, 0xC4, 0x08, 0xC3, 0x8B, 0x8F, 0xE4, 0x07, 0x00, 0x00};
    auto const base = reinterpret_cast<std::uintptr_t>(GetModuleHandleA("FFXiMain.dll"));
    if (!base) return nullptr;
    auto const* nt = reinterpret_cast<IMAGE_NT_HEADERS32 const*>(base + reinterpret_cast<IMAGE_DOS_HEADER const*>(base)->e_lfanew);
    auto const* s = IMAGE_FIRST_SECTION(nt);
    int n = 0; std::uintptr_t at = 0;
    for (unsigned i = 0; i < nt->FileHeader.NumberOfSections; ++i, ++s) {
        if (!(s->Characteristics & IMAGE_SCN_MEM_EXECUTE)) continue;
        std::uintptr_t const start = base + s->VirtualAddress; std::size_t const span = s->Misc.VirtualSize;
        if (span < 64 || !can_read(start, span)) continue;
        auto const* b = reinterpret_cast<unsigned char const*>(start);
        for (std::size_t o = 0; o + sizeof pattern <= span; ++o) if (b[o] == 0x83 && std::memcmp(b + o, pattern, sizeof pattern) == 0) { at = start + o; ++n; }
    }
    if (n == 1) g_loaded = reinterpret_cast<fn_loaded>(at);
    return g_loaded;
}
int fail(lua_State* L, char const* why) { L_.pushnil(L); L_.pushstring(L, why); return 2; }
int ALIGN __cdecl lua_look(lua_State* L) {
    char const* why = ""; auto const e = who(L, why);
    if (!e) return fail(L, why);
    char s[256]; int n = std::snprintf(s, sizeof s, "%.4f %.4f %u %.3f", static_cast<double>(get<float>(e + kSize)), static_cast<double>(get<float>(e + kHitbox)),
        static_cast<unsigned>(get<std::uint32_t>(e + kStatus)), static_cast<double>(get<float>(e + kSpeed)));
    for (int k = 0; k < 10 && n > 0 && n < 240; ++k) {
        char c[5] {}; std::memcpy(c, reinterpret_cast<void const*>(e + kMoves + static_cast<std::uintptr_t>(k) * 4), 4);
        for (int j = 0; j < 4; ++j) if (c[j] < 33 || c[j] > 126) c[j] = c[j] ? '?' : 0;
        n += std::snprintf(s + n, sizeof s - static_cast<std::size_t>(n), " %s", c[0] ? c : "-");
    }
    L_.pushstring(L, s); return 1;
}
int ALIGN __cdecl lua_ready(lua_State* L) {
    char const* why = ""; auto const e = who(L, why);
    if (!e) return fail(L, why);
    fn_loaded const f = find_loaded();
    if (!f) return fail(L, "the question wasn't found (game updated?)");
    std::uintptr_t const a = get<std::uint32_t>(e + kActor);
    L_.pushstring(L, (get<std::uint32_t>(e + 0x120) & 0x200) && a && can_read(a, 0x8C0) && f(a) ? "yes" : "no"); return 1;
}
int ALIGN __cdecl lua_size(lua_State* L) {
    char const* why = ""; auto const e = who(L, why);
    float const v = static_cast<float>(L_.tonumber(L, 3));
    if (e) {
        float const now = get<float>(e + kSize);             // what's there has to look like a size, or it isn't one any more
        if (!(now >= -1.001f && now <= 20.0f) || !(v == -1.0f || (v >= 0.0f && v <= 10.0f))) why = "that doesn't look like a size (game updated?)";
        else if (IsBadWritePtr(reinterpret_cast<void*>(e + kSize), 4)) why = "can't be written";
        else { std::memcpy(reinterpret_cast<void*>(e + kSize), &v, 4); return 0; }
    }
    L_.pushstring(L, why); return 1;
}
// one of the ten motions: another body left its own there (1un: running without its weapon), and this one doesn't know it
int ALIGN __cdecl lua_motion(lua_State* L) {
    char const* why = ""; auto const e = who(L, why);
    double const k = L_.tonumber(L, 3); char const* have = L_.tolstring(L, 4, nullptr); char const* want = L_.tolstring(L, 5, nullptr);
    if (e) {
        std::uintptr_t const at = e + kMoves + static_cast<std::uintptr_t>(k >= 0 && k < 10 ? k : 0) * 4;
        bool const good = want && (std::strcmp(want, "idl") == 0 || std::strcmp(want, "wlk") == 0 || std::strcmp(want, "run") == 0);
        if (!(k >= 0 && k < 10) || !good || !have || std::strlen(have) != 3 || have[0] < '1' || have[0] > '9') why = "not such a motion";
        else if (std::memcmp(reinterpret_cast<void const*>(at), have, 3) != 0) why = "something else is there";
        else if (IsBadWritePtr(reinterpret_cast<void*>(at), 4)) why = "can't be written";
        else { std::memcpy(reinterpret_cast<void*>(at), want, 3); return 0; }
    }
    L_.pushstring(L, why); return 1;
}
void lines(FILE* f, char const* name, std::uintptr_t at, std::size_t n) {
    std::fprintf(f, "[%s %08X]\n", name, static_cast<unsigned>(at));
    for (std::size_t o = 0; o < n; o += 16) {
        if (!can_read(at + o, 16)) break;
        std::fprintf(f, "%04X", static_cast<unsigned>(o));
        for (int k = 0; k < 4; ++k) std::fprintf(f, " %08X", static_cast<unsigned>(get<std::uint32_t>(at + o + static_cast<std::uintptr_t>(k) * 4)));
        std::fputc('\n', f);
    }
}
int ALIGN __cdecl lua_dump(lua_State* L) {
    char const* why = ""; auto const e = who(L, why); char const* path = L_.tolstring(L, 3, nullptr);
    FILE* f = e && path ? std::fopen(path, "w") : nullptr;
    if (!f) { L_.pushstring(L, e ? "the file can't be written" : why); return 1; }
    lines(f, "character", e, kLength - kLength % 16);
    std::uintptr_t const a = get<std::uint32_t>(e + kActor);
    if (a) lines(f, "actor", a, 0xC00);
    if (a && L_.gettop(L) > 3) for (std::uintptr_t o = 0; o < 0xC00; o += 4) {      // and the start of everything it points at
        std::uintptr_t const p = can_read(a + o, 4) ? get<std::uint32_t>(a + o) : 0;
        if (p < 0x10000 || p % 4 || (p >= a && p < a + 0xC00) || !can_read(p, 0x60)) continue;
        char name[24]; std::snprintf(name, sizeof name, "at %03X", static_cast<unsigned>(o)); lines(f, name, p, 0x60);
    }
    std::fclose(f); return 0;
}
}
extern "C" __declspec(dllexport) int ALIGN __cdecl luaopen__DressMem5(lua_State* L) {
    for (char const* host : {"LuaCore.dll", "lua51.dll", "lua5.1.dll"}) {
        HMODULE const m = GetModuleHandleA(host);
        if (!m) continue;
#define BIND(f) L_.f = reinterpret_cast<decltype(L_.f)>(reinterpret_cast<void*>(GetProcAddress(m, "lua_" #f)))
        BIND(createtable); BIND(pushcclosure); BIND(setfield); BIND(pushstring); BIND(pushnil); BIND(gettop); BIND(tonumber); BIND(tolstring);
#undef BIND
        if (!L_.createtable || !L_.pushcclosure || !L_.setfield || !L_.pushstring || !L_.pushnil || !L_.tonumber || !L_.tolstring) continue;
        L_.createtable(L, 0, 5);
        L_.pushcclosure(L, lua_ready, 0); L_.setfield(L, -2, "ready");
        L_.pushcclosure(L, lua_look, 0); L_.setfield(L, -2, "look");
        L_.pushcclosure(L, lua_size, 0); L_.setfield(L, -2, "size");
        L_.pushcclosure(L, lua_motion, 0); L_.setfield(L, -2, "motion");
        L_.pushcclosure(L, lua_dump, 0); L_.setfield(L, -2, "dump");
        return 1;
    }
    return 0;
}
BOOL WINAPI DllMain(HINSTANCE, DWORD, LPVOID) { return TRUE; }
