// _LibraArrow2.dll - hides the game's own target arrow while Libra draws one. (c) 2026 Draylo, BSD 3-Clause.
// The game draws its arrow and its target box (the name and bar by the party list) as one piece, so both go. That piece has two
// "is it shown" bytes, 1 or 0: this sets them to 0 each frame, and back when it's turned off. Nothing else is written, and no code is changed.
// Where they are is known from Ashita's hideparty addon by atom0s; this is written anew for Windower, and checks everything before it writes.
// The game never sets those bytes back by itself, and when your target is gone the piece can't be reached. So what was hidden is written down
// (in this game's own environment, so a reload of Libra still knows), and it's shown again as soon as it's there: call hide(false) every so often.
//   hide(true | false [, true: whoever hid it]) -> 'hidden' | 'shown' | 'none' (nothing targeted) | nil, why          state() -> what is there now
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <cstdint>
#include <cstring>
#include <initializer_list>
struct lua_State;
using lua_CFunction = int(__cdecl*)(lua_State*);
#define ALIGN __attribute__((force_align_arg_pointer))
namespace {
struct LuaApi {
    void(__cdecl* createtable)(lua_State*, int, int);
    void(__cdecl* pushcclosure)(lua_State*, lua_CFunction, int);
    void(__cdecl* setfield)(lua_State*, int, char const*);
    void(__cdecl* pushstring)(lua_State*, char const*);
    void(__cdecl* pushnil)(lua_State*);
    int(__cdecl* toboolean)(lua_State*, int);
} L_ {};
using U = std::uintptr_t;
U g_base = 0, g_end = 0, g_where = 0;                        // the game's module, and where it keeps its target piece
// the pieces hidden and not shown again yet: where each is, and in its two lowest bits (always 0 in an address) how its bytes were
constexpr char const* kNote = "LIBRA_ARROW_HIDDEN";
U g_owed[8] {}; int g_owe = 0;
bool g_known = false, g_any = false;                         // g_any: nothing written down yet in this game (an older Libra may have left it hidden)
void note() {
    char t[96]; int n = 0;
    t[n++] = '.';
    for (int i = 0; i < g_owe; ++i) { for (int k = 28; k >= 0; k -= 4) t[n++] = "0123456789ABCDEF"[(g_owed[i] >> k) & 15]; t[n++] = '.'; }
    t[n] = 0;
    SetEnvironmentVariableA(kNote, t);
}
void recall() {
    if (g_known) return;
    g_known = true;
    char t[128];
    DWORD const n = GetEnvironmentVariableA(kNote, t, sizeof(t));
    if (n == 0 || n >= sizeof(t)) { g_any = true; return; }
    for (DWORD i = 1; i + 8 < n && g_owe < 8; i += 9) {
        U v = 0; bool good = t[i + 8] == '.';
        for (int k = 0; k < 8; ++k) { char const c = t[i + static_cast<DWORD>(k)]; int const d = c >= '0' && c <= '9' ? c - '0' : c >= 'A' && c <= 'F' ? c - 'A' + 10 : -1; if (d < 0) good = false; v = v << 4 | static_cast<U>(d & 15); }
        if (!good) return;
        g_owed[g_owe++] = v;
    }
}
int owed(U it) { for (int i = 0; i < g_owe; ++i) if ((g_owed[i] & ~static_cast<U>(3)) == it) return i; return -1; }

bool can_read(U at, std::size_t n) { return at > 0xFFFF && !IsBadReadPtr(reinterpret_cast<void const*>(at), n); }
U get(U at) { U v = 0; if (can_read(at, 4)) std::memcpy(&v, reinterpret_cast<void const*>(at), 4); return v; }
bool in_game(U v) { return v >= g_base && v < g_end; }
// 66 C7 81 82 00 00 00 ?? ?? / C7 81 8C 00 00 00 ?? x4 / C7 81 90 00 00 00: the only place like it
bool like(unsigned char const* b) {
    static unsigned char const a[] = {0x66, 0xC7, 0x81, 0x82, 0, 0, 0}, c[] = {0xC7, 0x81, 0x8C, 0, 0, 0}, d[] = {0xC7, 0x81, 0x90, 0, 0, 0};
    return std::memcmp(b, a, 7) == 0 && std::memcmp(b + 9, c, 6) == 0 && std::memcmp(b + 19, d, 4) == 0;
}
char const* find() {
    if (g_where) return nullptr;
    g_base = reinterpret_cast<U>(GetModuleHandleA("FFXiMain.dll"));
    if (!g_base) return "the game isn't there";
    auto const* nt = reinterpret_cast<IMAGE_NT_HEADERS32 const*>(g_base + static_cast<U>(reinterpret_cast<IMAGE_DOS_HEADER const*>(g_base)->e_lfanew));
    g_end = g_base + nt->OptionalHeader.SizeOfImage;
    auto const* s = IMAGE_FIRST_SECTION(nt);
    U one = 0; int n = 0;
    for (unsigned i = 0; i < nt->FileHeader.NumberOfSections; ++i, ++s) {
        if (!(s->Characteristics & IMAGE_SCN_MEM_EXECUTE)) continue;
        U const start = g_base + s->VirtualAddress; std::size_t const span = s->Misc.VirtualSize;
        if (span < 64 || !can_read(start, span)) continue;
        auto const* b = reinterpret_cast<unsigned char const*>(start);
        for (std::size_t o = 0; o + 48 <= span; ++o) if (b[o] == 0x66 && like(b + o)) { if (!one) one = start + o; ++n; }
    }
    if (n != 1) return n ? "the game's target piece was found more than once" : "the game's target piece wasn't found (game updated?)";
    U const at = get(one + 0x23);
    if (!in_game(at) || (at & 3) || !can_read(at, 4)) return "the game's target piece isn't where it was (game updated?)";
    g_where = at;
    return nullptr;
}
// the piece as it is now: 0 and no reason when nothing is targeted
U piece(char const** why) {
    *why = nullptr;
    U const window = get(g_where);
    if (!window) return 0;
    U const it = get(window + 8);
    if (!it) return 0;
    if (!in_game(get(window)) || !can_read(it, 0x6C) || IsBadWritePtr(reinterpret_cast<void*>(it + 0x69), 2)) { *why = "the game's target piece isn't as it was"; return 0; }
    auto const* b = reinterpret_cast<unsigned char const*>(it + 0x69);
    if (b[0] > 1 || b[1] > 1) { *why = "the game's target piece isn't as it was (its shown bytes)"; return 0; }
    return it;
}
void put(U it, unsigned char a, unsigned char b) { auto* p = reinterpret_cast<unsigned char*>(it + 0x69); if (p[0] != a) p[0] = a; if (p[1] != b) p[1] = b; }
int ALIGN __cdecl lua_hide(lua_State* L) {
    bool const on = L_.toboolean(L, 1) != 0, whoever = L_.toboolean(L, 2) != 0;
    recall();
    char const* why = find();
    U it = 0;
    if (!why) it = piece(&why);
    if (why) { L_.pushnil(L); L_.pushstring(L, why); return 2; }
    if (!it) { L_.pushstring(L, "none"); return 1; }
    auto const* b = reinterpret_cast<unsigned char const*>(it + 0x69);
    bool const gone = !b[0] && !b[1];
    int const at = owed(it);
    if (on) {
        if (at < 0 && (!gone || g_any)) {                    // (hidden by somebody else already: theirs to show again)
            if (g_owe == 8) { std::memmove(g_owed, g_owed + 1, 7 * sizeof(U)); g_owe = 7; }
            g_owed[g_owe++] = it | (gone ? 3u : static_cast<U>(b[0] | b[1] << 1));
            note();
        }
        g_any = false;
        put(it, 0, 0);
        L_.pushstring(L, "hidden"); return 1;
    }
    if (gone && (at >= 0 || g_any || whoever)) { U const w = at >= 0 ? g_owed[at] & 3 : 3; put(it, w & 1, static_cast<unsigned char>(w >> 1)); }
    if (at >= 0) { for (int i = at; i + 1 < g_owe; ++i) g_owed[i] = g_owed[i + 1]; --g_owe; note(); }
    if (g_any) { g_any = false; note(); }
    L_.pushstring(L, b[0] || b[1] ? "shown" : "hidden by something else"); return 1;
}
int ALIGN __cdecl lua_state(lua_State* L) {
    char const* why = find();
    if (!why) { U const it = piece(&why); if (!why) why = !it ? "nothing targeted" : *reinterpret_cast<unsigned char const*>(it + 0x69) || *reinterpret_cast<unsigned char const*>(it + 0x6A) ? "shown" : "hidden"; }
    L_.pushstring(L, why); return 1;
}
}
extern "C" __declspec(dllexport) int ALIGN __cdecl luaopen__LibraArrow2(lua_State* L) {
    for (char const* host : {"LuaCore.dll", "lua51.dll", "lua5.1.dll"}) {
        HMODULE const m = GetModuleHandleA(host);
        if (!m) continue;
#define BIND(f) L_.f = reinterpret_cast<decltype(L_.f)>(reinterpret_cast<void*>(GetProcAddress(m, "lua_" #f)))
        BIND(createtable); BIND(pushcclosure); BIND(setfield); BIND(pushstring); BIND(pushnil); BIND(toboolean);
#undef BIND
        if (!L_.createtable || !L_.pushcclosure || !L_.setfield || !L_.pushstring || !L_.pushnil || !L_.toboolean) continue;
        L_.createtable(L, 0, 2);
        L_.pushcclosure(L, lua_hide, 0); L_.setfield(L, -2, "hide");
        L_.pushcclosure(L, lua_state, 0); L_.setfield(L, -2, "state");
        return 1;
    }
    return 0;
}
BOOL WINAPI DllMain(HINSTANCE, DWORD, LPVOID) { return TRUE; }     // (Libra calls hide(false) before it goes; what can't be reached then is written down)
