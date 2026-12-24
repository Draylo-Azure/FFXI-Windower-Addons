// _DressName.dll - shows another name over the head of the characters it's told, for DressUpPlus (Draylo), BSD 3-Clause.
// The name the game keeps isn't touched: GearSwap and the like go on reading the real one. Only the one place where the game, about to
// draw a name over a head, asks the character what it's called, gets the other one instead. So it looks the way the game draws names
// (distance, color, fading), and a name that the game wouldn't draw isn't drawn either.
// The few bytes that answer that question are in memory that belongs to no file and is never given back, so nothing points at this
// library when it's gone; it puts the game's own instruction back when it's told no names, and when it's unloaded.
//   names('id:name|id:name') -> 'on' | 'off' | nil, why
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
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
    char const*(__cdecl* tolstring)(lua_State*, int, std::size_t*);
} L_ {};

// mov edx,[esi] / mov ecx,esi / call [edx+0xCC] (what's your name) / push eax / lea eax,[esp+0x24] / push "%s"
constexpr unsigned char kBefore[] = {0x8B, 0x16, 0x8B, 0xCE}, kCall[] = {0xFF, 0x92, 0xCC, 0x00, 0x00, 0x00}, kAfter[] = {0x50, 0x8D, 0x44, 0x24, 0x24, 0x68};
constexpr char kMark[] = "DressUpPlus names 1";
constexpr std::uint32_t kNobody = 0xFFFFFFFF;
constexpr int kMost = 24;
struct Name { std::uint32_t id; char text[60]; };            // (the game draws 36 letters at most)
struct Page { char mark[32]; Name names[kMost + 1]; unsigned char code[128]; };       // (the last name is nobody's: where the search ends)
Page* g_page = nullptr;
std::uintptr_t g_at = 0;                                     // where the call is

bool can_read(std::uintptr_t at, std::size_t n) { return at > 0xFFFF && !IsBadReadPtr(reinterpret_cast<void const*>(at), n); }

void assemble(Page* p) {
    auto const names = static_cast<std::uint32_t>(reinterpret_cast<std::uintptr_t>(p->names));
    unsigned char* c = p->code;
    auto put = [&](std::initializer_list<unsigned char> l) { for (unsigned char b : l) *c++ = b; };
    put({0x56, 0x8B, 0xF1});                                 // push esi; mov esi,ecx                 the character's body
    put({0xFF, 0x92, 0xCC, 0, 0, 0});                        // call [edx+0xCC]                       eax: its name
    put({0x80, 0x38, 0x00, 0x74, 0x20});                     // cmp byte [eax],0; je out              (not to be shown)
    put({0x8B, 0x56, 0x70, 0x85, 0xD2, 0x74, 0x19});         // mov edx,[esi+0x70]; test; je out      the character itself
    put({0x8B, 0x52, 0x78});                                 // mov edx,[edx+0x78]                    its id
    *c++ = 0xB9; std::memcpy(c, &names, 4); c += 4;          // mov ecx,names
    put({0x83, 0x39, 0xFF, 0x74, 0x0C});                     // again: cmp dword [ecx],-1; je out
    put({0x39, 0x11, 0x74, 0x05});                           // cmp [ecx],edx; je found
    put({0x83, 0xC1, 0x40, 0xEB, 0xF2});                     // add ecx,64; jmp again
    put({0x8D, 0x41, 0x04});                                 // found: lea eax,[ecx+4]
    put({0x5E, 0xC3});                                       // out: pop esi; ret
}
// 0: nothing there, 1: the game's own call, 2: one of ours (then g_page is set)
int look(std::uintptr_t at) {
    auto const* b = reinterpret_cast<unsigned char const*>(at);
    if (std::memcmp(b, kCall, sizeof kCall) == 0) return 1;
    if (b[0] != 0xE8 || b[5] != 0x90) return 0;
    std::int32_t far_; std::memcpy(&far_, b + 1, 4);
    std::uintptr_t const page = at + 5 + static_cast<std::uintptr_t>(far_) - offsetof(Page, code);
    if (!can_read(page, sizeof(Page)) || std::memcmp(reinterpret_cast<void const*>(page), kMark, sizeof kMark) != 0) return 0;
    g_page = reinterpret_cast<Page*>(page);
    return 2;
}
bool find() {
    if (g_at) return true;
    auto const base = reinterpret_cast<std::uintptr_t>(GetModuleHandleA("FFXiMain.dll"));
    if (!base) return false;
    auto const* nt = reinterpret_cast<IMAGE_NT_HEADERS32 const*>(base + static_cast<std::uintptr_t>(reinterpret_cast<IMAGE_DOS_HEADER const*>(base)->e_lfanew));
    auto const* s = IMAGE_FIRST_SECTION(nt);
    std::uintptr_t one = 0; int n = 0;
    for (unsigned i = 0; i < nt->FileHeader.NumberOfSections; ++i, ++s) {
        if (!(s->Characteristics & IMAGE_SCN_MEM_EXECUTE)) continue;
        std::uintptr_t const start = base + s->VirtualAddress; std::size_t const span = s->Misc.VirtualSize;
        if (span < 32 || !can_read(start, span)) continue;
        auto const* b = reinterpret_cast<unsigned char const*>(start);
        for (std::size_t o = 0; o + 16 <= span; ++o)
            if (b[o] == 0x8B && std::memcmp(b + o, kBefore, 4) == 0 && std::memcmp(b + o + 10, kAfter, sizeof kAfter) == 0 && look(start + o + 4)) { one = start + o + 4; ++n; }
    }
    if (n != 1) return false;                                // (two of them: which one draws?)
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
void off() { if (g_at && can_read(g_at, 6) && look(g_at) == 2) write(kCall); }

int fail(lua_State* L, char const* why) { L_.pushnil(L); L_.pushstring(L, why); return 2; }
int ALIGN __cdecl lua_names(lua_State* L) {
    std::size_t n = 0; char const* s = L_.tolstring(L, 1, &n);
    if (!s || !n) { off(); L_.pushstring(L, "off"); return 1; }
    if (!find()) return fail(L, "where the game draws names wasn't found (game updated?)");
    int const have = look(g_at);
    if (!have) return fail(L, "something else is there");
    if (!g_page) {
        g_page = static_cast<Page*>(VirtualAlloc(nullptr, sizeof(Page), MEM_COMMIT | MEM_RESERVE, PAGE_EXECUTE_READWRITE));
        if (!g_page) return fail(L, "no memory");
        std::memcpy(g_page->mark, kMark, sizeof kMark);
        for (Name& e : g_page->names) e.id = kNobody;
        assemble(g_page);
        FlushInstructionCache(GetCurrentProcess(), g_page->code, sizeof g_page->code);
    }
    int k = 0;                                               // (the game draws in this same thread, so it never sees half a list)
    while (*s && k < kMost) {
        char* end = nullptr; unsigned long const id = std::strtoul(s, &end, 10);
        if (end == s || *end != ':') return fail(L, "not a list of names");
        s = end + 1;
        std::size_t len = std::strcspn(s, "|");
        if (id && id != kNobody && len) {
            Name& e = g_page->names[k++];
            std::size_t const keep = len < 36 ? len : 36;
            std::memcpy(e.text, s, keep); e.text[keep] = 0; e.id = static_cast<std::uint32_t>(id);
        }
        s += len; if (*s == '|') ++s;
    }
    g_page->names[k].id = kNobody;
    if (have == 1) {
        unsigned char six[6] = {0xE8, 0, 0, 0, 0, 0x90};
        auto const far_ = static_cast<std::int32_t>(reinterpret_cast<std::uintptr_t>(g_page->code) - (g_at + 5));
        std::memcpy(six + 1, &far_, 4);
        if (!write(six)) return fail(L, "can't be written");
    }
    L_.pushstring(L, "on"); return 1;
}
}
extern "C" __declspec(dllexport) int ALIGN __cdecl luaopen__DressName(lua_State* L) {
    for (char const* host : {"LuaCore.dll", "lua51.dll", "lua5.1.dll"}) {
        HMODULE const m = GetModuleHandleA(host);
        if (!m) continue;
#define BIND(f) L_.f = reinterpret_cast<decltype(L_.f)>(reinterpret_cast<void*>(GetProcAddress(m, "lua_" #f)))
        BIND(createtable); BIND(pushcclosure); BIND(setfield); BIND(pushstring); BIND(pushnil); BIND(tolstring);
#undef BIND
        if (!L_.createtable || !L_.pushcclosure || !L_.setfield || !L_.pushstring || !L_.pushnil || !L_.tolstring) continue;
        L_.createtable(L, 0, 1);
        L_.pushcclosure(L, lua_names, 0); L_.setfield(L, -2, "names");
        return 1;
    }
    return 0;
}
BOOL WINAPI DllMain(HINSTANCE, DWORD why, LPVOID leaving) { if (why == DLL_PROCESS_DETACH && !leaving) off(); return TRUE; }
