// _LibraName.dll - lets Libra leave out the game's own name over a character's head, to put its own there. (c) 2026 Draylo, BSD 3-Clause.
// Nothing the game keeps is changed, so every addon still reads the real name. Only the one place where the game, about to draw a name
// over a head, asks what it is, gets an empty one for the ids it's told. DressUpPlus changes pets' names at that same place: this
// keeps to its layout (plate2.h), so both work at once, in any order. The game's own instruction is put back when neither needs it.
//   hide('id id id') -> 'on' | 'off' | nil, why          state() -> what is there now
//   seen() -> 'id id': whose name the game was about to draw since it was last asked (so nobody gets a name the game wouldn't show)
//   dressed(id) -> the name DressUpPlus gives this one, or nil
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <cstdlib>
#include "plate2.h"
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
    char const*(__cdecl* tolstring)(lua_State*, int, std::size_t*);
} L_ {};
Page* g_page = nullptr;                                      // both are never given back: the game may be told to go there at any time
Mine* g_mine = nullptr;
std::uintptr_t g_at = 0;
bool g_ours = false;                                         // the code in g_page is this library's

std::uint32_t addr(void const* p) { return static_cast<std::uint32_t>(reinterpret_cast<std::uintptr_t>(p)); }
bool can_read(std::uintptr_t at, std::size_t n) { return at > 0xFFFF && !IsBadReadPtr(reinterpret_cast<void const*>(at), n); }

// 0: something else, 1: the game's own call, 2: a page of this layout (then page is set)
int look(std::uintptr_t at, Page** page) {
    auto const* b = reinterpret_cast<unsigned char const*>(at);
    if (std::memcmp(b, kCall, sizeof kCall) == 0) return 1;
    if (b[0] != 0xE8 || b[5] != 0x90) return 0;
    std::int32_t far_; std::memcpy(&far_, b + 1, 4);
    std::uintptr_t const p = at + 5 + static_cast<std::uintptr_t>(far_) - offsetof(Page, code);
    if (!can_read(p, sizeof(Page)) || std::memcmp(reinterpret_cast<void const*>(p), kMark, sizeof kMark) != 0) return 0;
    *page = reinterpret_cast<Page*>(p);
    return 2;
}
bool find() {
    if (g_at) return true;
    auto const base = reinterpret_cast<std::uintptr_t>(GetModuleHandleA("FFXiMain.dll"));
    if (!base) return false;
    auto const* nt = reinterpret_cast<IMAGE_NT_HEADERS32 const*>(base + static_cast<std::uintptr_t>(reinterpret_cast<IMAGE_DOS_HEADER const*>(base)->e_lfanew));
    auto const* s = IMAGE_FIRST_SECTION(nt);
    std::uintptr_t one = 0; int n = 0; Page* p = nullptr;
    for (unsigned i = 0; i < nt->FileHeader.NumberOfSections; ++i, ++s) {
        if (!(s->Characteristics & IMAGE_SCN_MEM_EXECUTE)) continue;
        std::uintptr_t const start = base + s->VirtualAddress; std::size_t const span = s->Misc.VirtualSize;
        if (span < 32 || !can_read(start, span)) continue;
        auto const* b = reinterpret_cast<unsigned char const*>(start);
        for (std::size_t o = 0; o + 16 <= span; ++o)
            if (b[o] == 0x8B && std::memcmp(b + o, kBefore, 4) == 0 && std::memcmp(b + o + 10, kAfter, sizeof kAfter) == 0 && look(start + o + 4, &p)) { one = start + o + 4; ++n; }
    }
    if (n != 1) return false;                                // (none, or two of them: leave it all alone)
    g_at = one;
    return true;
}
bool write(unsigned char const* six) {
    DWORD was = 0, dummy = 0;
    if (!VirtualProtect(reinterpret_cast<void*>(g_at), 6, PAGE_EXECUTE_READWRITE, &was)) return false;
    std::memcpy(reinterpret_cast<void*>(g_at), six, 6);
    VirtualProtect(reinterpret_cast<void*>(g_at), 6, was, &dummy);
    FlushInstructionCache(GetCurrentProcess(), reinterpret_cast<void const*>(g_at), 6);
    return true;
}
void off() {
    if (g_mine) { g_mine->ids[0] = kNobody; std::memset(g_mine->seen, 0, sizeof g_mine->seen); }
    Page* p = nullptr;
    if (g_at && can_read(g_at, 6) && look(g_at, &p) == 2 && p->names[0].id == kNobody) write(kCall);      // (DressUpPlus still has names there: stays)
}
int fail(lua_State* L, char const* why) { L_.pushnil(L); L_.pushstring(L, why); return 2; }
int ALIGN __cdecl lua_hide(lua_State* L) {
    std::size_t n = 0; char const* s = L_.tolstring(L, 1, &n);
    if (!s || !n) { off(); L_.pushstring(L, "off"); return 1; }
    std::uint32_t ids[kBlank]; int k = 0;
    while (*s && k < kBlank) {
        char* end = nullptr; unsigned long const id = std::strtoul(s, &end, 10);
        if (end == s) return fail(L, "not a list of ids");
        if (id && id != kNobody) ids[k++] = static_cast<std::uint32_t>(id);
        s = end; while (*s == ' ') ++s;
    }
    if (!find()) return fail(L, "where the game draws names wasn't found (game updated?)");
    Page* there = nullptr;
    int const have = look(g_at, &there);
    if (!have) return fail(L, "another addon changed that place");
    if (!g_mine) {
        g_mine = static_cast<Mine*>(VirtualAlloc(nullptr, sizeof(Mine), MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE));
        if (!g_mine) return fail(L, "no memory");
        std::memcpy(g_mine->mark, "Libra names 2", 14);
        g_mine->none = 0;
        for (std::uint32_t& id : g_mine->ids) id = kNobody;
    }
    if (have == 2 && there != g_page) { g_page = there; g_ours = false; }      // DressUpPlus was here first: its page, its names
    if (!g_page) {
        g_page = static_cast<Page*>(VirtualAlloc(nullptr, sizeof(Page), MEM_COMMIT | MEM_RESERVE, PAGE_EXECUTE_READWRITE));
        if (!g_page) return fail(L, "no memory");
        std::memcpy(g_page->mark, kMark, sizeof kMark);
        for (Name& e : g_page->names) e.id = kNobody;
        g_ours = false;
    }
    if (have == 1) g_page->names[0].id = kNobody;            // (nobody is using it: names DressUpPlus left behind stay gone)
    unsigned char code[128];
    std::size_t const len = assemble(code, addr(g_page->names), addr(g_mine->ids), addr(&g_mine->none));
    if (len > sizeof code) return fail(L, "too long");
    if (!g_ours || std::memcmp(g_page->code, code, len) != 0) {       // (the game draws in this same thread: never halfway through it)
        std::memcpy(g_page->code, code, len);
        FlushInstructionCache(GetCurrentProcess(), g_page->code, sizeof g_page->code);
        g_ours = true;
    }
    for (int i = 0; i < k; ++i) { if (g_mine->ids[i] != ids[i]) g_mine->seen[i] = 0; g_mine->ids[i] = ids[i]; }
    g_mine->ids[k] = kNobody;
    g_mine->seen[k] = 0;
    if (have == 1) {
        unsigned char six[6] = {0xE8, 0, 0, 0, 0, 0x90};
        auto const far_ = static_cast<std::int32_t>(addr(g_page->code) - static_cast<std::uint32_t>(g_at + 5));
        std::memcpy(six + 1, &far_, 4);
        if (!write(six)) return fail(L, "can't be written");
    }
    L_.pushstring(L, "on"); return 1;
}
int ALIGN __cdecl lua_seen(lua_State* L) {
    static char out[kBlank * 11 + 1];
    std::size_t n = 0;
    if (g_mine) for (int i = 0; i < kBlank && g_mine->ids[i] != kNobody; ++i) {
        if (!g_mine->seen[i]) continue;
        g_mine->seen[i] = 0;
        if (n) out[n++] = ' ';
        char digits[10]; int d = 0;
        for (std::uint32_t v = g_mine->ids[i]; d == 0 || v; v /= 10) digits[d++] = static_cast<char>('0' + v % 10);
        while (d) out[n++] = digits[--d];
    }
    out[n] = 0;
    L_.pushstring(L, out); return 1;
}
int ALIGN __cdecl lua_dressed(lua_State* L) {
    char const* s = L_.tolstring(L, 1, nullptr);
    unsigned long const id = s ? std::strtoul(s, nullptr, 10) : 0;
    Page* p = nullptr;
    if (id && find() && look(g_at, &p) == 2) for (int i = 0; i < kMost && p->names[i].id != kNobody; ++i) if (p->names[i].id == id) {
        char text[61] {};
        std::memcpy(text, p->names[i].text, 60);
        L_.pushstring(L, text); return 1;
    }
    L_.pushnil(L); return 1;
}
int ALIGN __cdecl lua_state(lua_State* L) {
    Page* p = nullptr;
    int const v = find() ? look(g_at, &p) : -1;
    L_.pushstring(L, v == -1 ? "not found" : v == 0 ? "something else" : v == 1 ? "the game's own" : p->names[0].id == kNobody ? "changed" : "changed, with DressUpPlus names");
    return 1;
}
}
extern "C" __declspec(dllexport) int ALIGN __cdecl luaopen__LibraName2(lua_State* L) {
    for (char const* host : {"LuaCore.dll", "lua51.dll", "lua5.1.dll"}) {
        HMODULE const m = GetModuleHandleA(host);
        if (!m) continue;
#define BIND(f) L_.f = reinterpret_cast<decltype(L_.f)>(reinterpret_cast<void*>(GetProcAddress(m, "lua_" #f)))
        BIND(createtable); BIND(pushcclosure); BIND(setfield); BIND(pushstring); BIND(pushnil); BIND(tolstring);
#undef BIND
        if (!L_.createtable || !L_.pushcclosure || !L_.setfield || !L_.pushstring || !L_.pushnil || !L_.tolstring) continue;
        L_.createtable(L, 0, 4);
        L_.pushcclosure(L, lua_hide, 0); L_.setfield(L, -2, "hide");
        L_.pushcclosure(L, lua_seen, 0); L_.setfield(L, -2, "seen");
        L_.pushcclosure(L, lua_dressed, 0); L_.setfield(L, -2, "dressed");
        L_.pushcclosure(L, lua_state, 0); L_.setfield(L, -2, "state");
        return 1;
    }
    return 0;
}
BOOL WINAPI DllMain(HINSTANCE, DWORD why, LPVOID leaving) { if (why == DLL_PROCESS_DETACH && !leaving) off(); return TRUE; }
