// _DressCast15.dll - what the body of one character can cast, for DressUpPlus (Draylo), BSD 3-Clause. Nothing is hooked, no thread runs.
// A monster's body has a cast and a release for each kind of magic, but hardly any has them for blue magic. Those for ninjutsu are made
// the same way: only names differ. blue() gives them the names of blue magic, in the memory of this game only, and back. It writes nothing
// unless all of it looks exactly as it should. check() only reads, and writes down what it found in a file.
// How to find the list of characters is from TargetRing (Copyright (c) 2026, Broguypal, BSD 3-Clause).
// arrive(): when a pet is called, the game starts 'spop' on it. Monsters have none, so they get the one that's there for all, which plays
// the light of Call Beast. That scene's number is changed to another of the game's own (an avatar's), and back.
// The same for 'sdep', when a pet is let go.   arrive(number of the scene, or 0: as it was; 2: sdep) -> "done" | nil, why
// trim(): the black portal in the ground from Odin's cutscenes (file 56756) is in several parts, made for a long scene. In the copy the
// game has loaded, two of them that aren't needed get new steps, out of the file's own effects: one that opens the portal, lets somebody
// appear and closes it (s002), and one where they disappear (klal). What would be played first (s000) does nothing any more, it only
// lasts, which keeps the file loaded. Both can also make the body do a movement of its own, and begin another file's scene.
//   trim(1 called, 2 let go, 3 nothing for now; with the portal 1 or 0; a movement ('sp0?') or ''; how long, in 1/60 s; a scene or 0; 1: the portal behind) -> "done" | "there" | nil, why
// jump(): Odin leaping out of the ground (file 56758) is in a part the game can't begin with, as that has to be called main. So its part
// s001 is called main, and the leap comes sooner, ends in the air over the portal and leaves him visible.   jump(1, or 0: its name back)
// wav(a sound of the game, file to write) -> seconds | nil, why
//   check(index, id, file) -> nil | why     blue(index, id, 1 or 0) -> "done" | "there" (nothing to do) | nil, why
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <algorithm>
#include <initializer_list>
#include <vector>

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
constexpr std::uintptr_t kIndex = 0x74, kId = 0x78, kActor = 0xA0, kLength = 0x2AC;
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
void lines(FILE* f, std::uintptr_t at, std::size_t n) {
    for (std::size_t o = 0; o < n; o += 16) {
        if (!can_read(at + o, 16)) { std::fputs("  (unreadable)\n", f); return; }
        std::fprintf(f, "  %03X", static_cast<unsigned>(o));
        for (int k = 0; k < 4; ++k) std::fprintf(f, " %08X", static_cast<unsigned>(get<std::uint32_t>(at + o + static_cast<std::uintptr_t>(k) * 4)));
        std::fputs("  ", f);
        for (int k = 0; k < 16; ++k) { char const c = get<char>(at + o + static_cast<std::uintptr_t>(k)); std::fputc(c > 32 && c < 127 ? c : '.', f); }
        std::fputc('\n', f);
    }
}
std::uintptr_t at32(std::uintptr_t p) { return p % 4 == 0 && can_read(p, 4) ? get<std::uint32_t>(p) : 0; }
// the parts of one loaded file: each knows the next one
void parts(FILE* f, char const* from, std::uintptr_t handle, char const* const* wanted, bool all) {
    std::uintptr_t node = at32(handle);
    std::fprintf(f, "[%s] handle %08X part %08X\n", from, static_cast<unsigned>(handle), static_cast<unsigned>(node));
    int n = 0;
    for (; node && n < 6000; ++n) {
        if (node % 4 || !can_read(node, 0x30)) { std::fprintf(f, "  part %d is unreadable (%08X)\n", n, static_cast<unsigned>(node)); break; }
        char name[5] {}; std::memcpy(name, reinterpret_cast<void const*>(node + 0x20), 4);
        for (int k = 0; k < 4; ++k) if (name[k] < 33 || name[k] > 126) name[k] = name[k] ? '?' : 0;
        unsigned const type = get<std::uint32_t>(node + 0x24) & 0x7F;
        if (all && (type == 7 || type == 1 || type == 0)) std::fprintf(f, "  %d %s type %u at %08X\n", n, name, type, static_cast<unsigned>(node));
        for (char const* const* w = wanted; *w; ++w) if (type == 7 && std::strcmp(*w, name) == 0) {
            std::fprintf(f, " {%s} part %d at %08X own handle %08X -> %08X\n", name, n, static_cast<unsigned>(node), static_cast<unsigned>(at32(node + 0x14)), static_cast<unsigned>(at32(at32(node + 0x14))));
            lines(f, node, 0x120);
            std::uintptr_t const steps = at32(node + 0x74);
            std::fprintf(f, " steps at %08X (part + %d)\n", static_cast<unsigned>(steps), static_cast<int>(steps - node));
            if (steps < node || steps >= node + 0x100) lines(f, steps, 0xA0);
        }
        node = at32(at32(node + 8));
    }
    std::fprintf(f, "  %d parts\n", n);
}
int ALIGN __cdecl lua_check(lua_State* L) {
    char const* why = ""; auto const e = who(L, why); char const* path = L_.tolstring(L, 3, nullptr);
    FILE* f = e && path ? std::fopen(path, "w") : nullptr;
    if (!f) { L_.pushstring(L, e ? "the file can't be written" : why); return 1; }
    auto const base = reinterpret_cast<std::uintptr_t>(GetModuleHandleA("FFXiMain.dll"));
    std::fprintf(f, "game at %08X\n", static_cast<unsigned>(base));
    for (std::uintptr_t o : {0xCE570u, 0x84D20u, 0x5DAB4u, 0x9E4F0u}) { std::fprintf(f, "code %05X\n", static_cast<unsigned>(o)); lines(f, base + o, 16); }
    std::uintptr_t const a = at32(e + kActor);
    std::fprintf(f, "actor %08X, its functions at game + %X, casting %08X\n", static_cast<unsigned>(a), static_cast<unsigned>(at32(a) - base), static_cast<unsigned>(at32(a + 0xA0)));
    static char const* const body[] = {"caso", "shso", "cabl", "shbl", "cabk", "shbk", "cast", "shot", nullptr};
    static char const* const common[] = {"neao", "shao", "stbl", "wash", "eis6", "stso", "waso", "ner5", nullptr};
    if (a) {
        parts(f, "0B4", at32(a + 0xB4), body, true);
        parts(f, "864", at32(a + 0x864), body, true);
        std::uintptr_t q = at32(a + 0x7E4);
        for (int k = 0; q && k < 100; ++k) { std::uintptr_t const b = at32(q + 4); if (!b) break; q = b; }
        for (int k = 0; q && k < 12; ++k) { char s[24]; std::snprintf(s, sizeof s, "7E4 list %d", k); parts(f, s, at32(q + 0x1C), body, true); q = at32(q + 8); }
    }
    parts(f, "common", at32(at32(base + 0x47E2D8) + 0x40008), common, false);
    std::fclose(f); return 0;
}
constexpr std::uint32_t tag(char const* s) { return static_cast<std::uint32_t>(static_cast<unsigned char>(s[0])) | static_cast<std::uint32_t>(static_cast<unsigned char>(s[1])) << 8 | static_cast<std::uint32_t>(static_cast<unsigned char>(s[2])) << 16 | static_cast<std::uint32_t>(static_cast<unsigned char>(s[3])) << 24; }
std::uintptr_t find_part(std::uintptr_t handle, std::uint32_t name) {
    std::uintptr_t node = at32(handle);
    for (int n = 0; node && n < 6000; ++n) {
        if (node % 4 || !can_read(node, 0x30)) return 0;
        if ((get<std::uint32_t>(node + 0x24) & 0x7F) == 7 && get<std::uint32_t>(node + 0x20) == name) return node;
        node = at32(at32(node + 8));
    }
    return 0;
}
// is it made of exactly these steps? 3: do it as well, 3B: the same for the weapon
struct Step { std::uint32_t kind, wait; char const* name; };
bool made_of(std::uintptr_t node, Step const* steps, int n) {
    std::uintptr_t const at = node + 0xA0;
    if (!can_read(node, 0xA0 + 8 + static_cast<std::size_t>(n) * 16 + 4) || get<std::uint32_t>(node + 0x74) != at) return false;
    if (get<std::uint32_t>(at) != 0x201 || get<std::uint32_t>(at + 4) != 0) return false;
    for (int k = 0; k < n; ++k) {
        std::uintptr_t const s = at + 8 + static_cast<std::uintptr_t>(k) * 16;
        if (get<std::uint32_t>(s) != steps[k].kind || get<std::uint32_t>(s + 4) != steps[k].wait || get<std::uint32_t>(s + 8) != tag(steps[k].name)) return false;
    }
    return get<std::uint32_t>(at + 8 + static_cast<std::uintptr_t>(n) * 16) == 0x200;
}
void put(std::uintptr_t at, std::uint32_t v) { std::memcpy(reinterpret_cast<void*>(at), &v, 4); }
void rename(std::uintptr_t node, char const* name, Step const* steps, int n, Step const* old) {
    for (int k = 0; k < n; ++k) if (std::strcmp(steps[k].name, old[k].name) != 0) {
        std::uintptr_t const s = node + 0xA8 + static_cast<std::uintptr_t>(k) * 16;
        put(s + 8, tag(steps[k].name)); put(s + 12, 0);          // (where that one is: the game looks for it when it's needed)
    }
    put(node + 0x20, tag(name));
}
int ALIGN __cdecl lua_blue(lua_State* L) {
    static Step const cast_nj[] = {{0x403, 0, "sei5"}, {0x403, 0, "cast"}}, cast_bl[] = {{0x403, 0, "neao"}, {0x403, 0, "cast"}};
    static Step const shot_nj[] = {{0x403, 0, "ner3"}, {0x403, 0, "stnj"}, {0x403, 1, "shot"}, {0x43B, 0, "wash"}}, shot_bl[] = {{0x403, 0, "shao"}, {0x403, 0, "stbl"}, {0x403, 1, "shot"}, {0x43B, 0, "wash"}};
    static unsigned char const search[] = {0x83, 0xEC, 0x24, 0x53, 0x8B, 0xD9, 0x55, 0x56, 0x8B, 0x8B, 0xE4, 0x07, 0x00, 0x00};
    auto no = [&](char const* why) { L_.pushnil(L); L_.pushstring(L, why); return 2; };
    char const* why = ""; auto const e = who(L, why);
    if (!e) return no(why);
    auto const base = reinterpret_cast<std::uintptr_t>(GetModuleHandleA("FFXiMain.dll"));
    if (!can_read(base + 0xCE570, sizeof search) || std::memcmp(reinterpret_cast<void const*>(base + 0xCE570), search, sizeof search) != 0) return no("the game was updated");
    std::uintptr_t const a = at32(e + kActor), file = a ? at32(a + 0xB4) : 0;
    if (!file || at32(a + 0x7E4) || at32(a + 0x864)) return no("this body is put together in another way");
    bool const on = L_.tonumber(L, 3) != 0;
    std::uintptr_t const c = find_part(file, tag(on ? "canj" : "cabl")), s = find_part(file, tag(on ? "shnj" : "shbl"));
    if (on) {
        std::uintptr_t const c2 = find_part(file, tag("cabl")), s2 = find_part(file, tag("shbl"));
        if (c2 && s2) { L_.pushstring(L, "there"); return 1; }
        if (c2 || s2) return no("it has half of it");
    }
    if (!c || !s) return no("it can't cast");
    if (!made_of(c, on ? cast_nj : cast_bl, 2) || !made_of(s, on ? shot_nj : shot_bl, 4)) return no("it casts in another way");
    if (IsBadWritePtr(reinterpret_cast<void*>(c + 0x20), 0xB0) || IsBadWritePtr(reinterpret_cast<void*>(s + 0x20), 0xD0)) return no("can't be written");
    rename(c, on ? "cabl" : "canj", on ? cast_bl : cast_nj, 2, on ? cast_nj : cast_bl);
    rename(s, on ? "shbl" : "shnj", on ? shot_bl : shot_nj, 4, on ? shot_nj : shot_bl);
    L_.pushstring(L, "done"); return 1;
}
int ALIGN __cdecl lua_arrive(lua_State* L) {
    // mov edx,[esi+88] / push eax / mov ecx,edi / mov eax,[edx+8] / push eax / call [ebx+2C4]: the number is read when it's played
    static unsigned char const reads[] = {0x8B, 0x96, 0x88, 0x00, 0x00, 0x00, 0x50, 0x8B, 0xCF, 0x8B, 0x42, 0x08, 0x50, 0xFF, 0x93, 0xC4, 0x02, 0x00, 0x00};
    auto no = [&](char const* why) { L_.pushnil(L); L_.pushstring(L, why); return 2; };
    auto const base = reinterpret_cast<std::uintptr_t>(GetModuleHandleA("FFXiMain.dll"));
    if (!base || !can_read(base + 0x58549, sizeof reads) || std::memcmp(reinterpret_cast<void const*>(base + 0x58549), reads, sizeof reads) != 0) return no("the game was updated");
    bool const gone = L_.tonumber(L, 2) == 2;
    std::uint32_t const usual = gone ? 617 : 616;
    double const asked = L_.tonumber(L, 1);
    std::uint32_t const n = asked >= 600 && asked < 100000 ? static_cast<std::uint32_t>(asked) : asked == 0 ? usual : 0;
    if (!n) return no("no such scene");
    std::uintptr_t const held = can_read(base + 0x47E2D8, 4) ? at32(base + 0x47E2D8) : 0, node = held ? find_part(at32(held + 0x40008), tag(gone ? "sdep" : "spop")) : 0;
    if (!node || !can_read(node, 0xB8)) return no("the game's file isn't there");
    if (!can_read(node, 0xD0)) return no("the game's file isn't there");
    // as it is: nothing, the scene, the end. For somebody who leaves there's just room for more: their body is kept, then the scene, then
    // a while in which nothing happens. The body and everything around it is there only until the last step is done
    constexpr std::uint32_t KEPT = 430;
    auto const at = [&](int k) { return node + 0xA0 + static_cast<std::uintptr_t>(k) * 4; };
    auto const is = [&](int k, std::uint32_t v) { return get<std::uint32_t>(at(k)) == v; };
    bool const plain = is(0, 0x201) && is(1, 0) && is(2, 0x319) && is(3, 0) && is(5, 0x200);
    bool const longer = gone && is(0, 0x407) && is(1, KEPT << 16) && is(4, 0x319) && is(5, 0) && is(7, 0x201) && is(8, KEPT) && is(9, 0x200);
    // or: kept, the scene, after a while it fades (for a scene that doesn't do that itself), and again a while
    bool const fading = gone && is(0, 0x207) && is(1, KEPT << 16) && is(2, 0x319) && is(5, 0x329) && is(8, 0x201) && is(10, 0x200);
    std::uint32_t const now = get<std::uint32_t>(at(longer ? 6 : 4)), fade = gone ? static_cast<std::uint32_t>(std::min(std::max(L_.tonumber(L, 3), 0.0), 300.0)) : 0;
    if (get<std::uint32_t>(node + 0x74) != node + 0xA0 || (!plain && !longer && !fading) || now < 600 || now >= 100000) return no("it's put together in another way");
    if (gone && (get<std::uint32_t>(node + 0x24) >> 7 & 0x7FFFF) * 16 < 0x80) return no("there's no room in it");
    bool const want = gone && n != usual;
    // (put back, the while and its end stay behind the usual end: somebody may be in the middle of it)
    if (now != n || fading || fade || want != longer) {
        if (IsBadWritePtr(reinterpret_cast<void*>(node + 0xA0), 0x30)) return no("can't be written");
        if (!want && !longer && !fading) put(at(4), n);
        else {
            std::uint32_t const keep[12] = {0x407, KEPT << 16, 0, 0, 0x319, 0, n, 0x201, KEPT, 0x200, 0, 0}, usually[12] = {0x201, 0, 0x319, 0, n, 0x200, 0, 0x201, KEPT, 0x200, 0, 0};
            std::uint32_t const out[12] = {0x207, KEPT << 16, 0x319, fade, n, 0x329, 60u << 16 | 90, 0x00808080, 0x201, KEPT - 90 - fade, 0x200, 0};
            for (int k = 0; k < 12; ++k) put(at(k), want && fade ? out[k] : want ? keep[k] : usually[k]);
        }
    }
    L_.pushstring(L, "done"); return 1;
}
std::uintptr_t loaded(std::uint32_t file, char const*& why) {        // as the game itself looks for one by its number
    auto const base = reinterpret_cast<std::uintptr_t>(GetModuleHandleA("FFXiMain.dll"));
    // mov eax,[list of the files that are loaded] / test eax,eax / je
    if (!base || !can_read(base + 0x731D0, 9) || get<unsigned char>(base + 0x731D0) != 0xA1 || get<std::uint32_t>(base + 0x731D1) != base + 0x47E134 || get<std::uint16_t>(base + 0x731D5) != 0xC085) { why = "the game was updated"; return 0; }
    std::uintptr_t node = at32(at32(base + 0x47E134));
    for (int n = 0; node && n < 8000; ++n) {
        if (node % 4 || !can_read(node, 0x38)) { why = "the list of files can't be read"; return 0; }
        if (get<std::uint32_t>(node + 0x34) == file && at32(at32(node + 0x28)) == node) return node;
        node = at32(at32(node + 0x10));
    }
    why = "not loaded"; return 0;
}
// Where the portal opens: each of its effects has a place of its own, in yalms ahead of (x), under (y) and beside (z) the one it's for.
// The same numbers are looked for in all of them, so it's certain where they are in memory before any is changed
static bool behind = false; static char where_note[900] = "";
bool portal_at(std::uintptr_t handle, float x) {
    struct Effect { char const* name; int at; float y; };
    static Effect const all[] = {{"rng4", 0xA0, -0.1f}, {"rng2", 0xA0, -0.1f}, {"fir2", 0xA0, -0.3f}, {"fir1", 0xA0, -0.3f}, {"fir0", 0xA0, -0.3f}, {"un00", 0xA0, -0.1f}, {"bp00", 0xA0, -0.1f},
        {"dis2", 0xA0, -0.1f}, {"rng0", 0xA0, -0.1f}, {"bp03", 0xA0, -0.1f}, {"rng3", 0xA0, -0.1f}, {"fir8", 0xB0, -0.3f}, {"rng8", 0xA0, -0.1f}, {"dis4", 0xA0, -0.1f}, {"ina3", 0xA0, 0.5f},
        {"rng9", 0xA0, -0.1f}, {"tub7", 0xA0, -0.5f}, {"pp05", 0xA0, -0.1f}};
    constexpr int count = sizeof all / sizeof *all;
    std::uintptr_t part[count] = {}, node = at32(handle); int found = 0;
    for (int n = 0; node && n < 6000; ++n) {
        if (node % 4 || !can_read(node, 0x30)) return false;
        if ((get<std::uint32_t>(node + 0x24) & 0x7F) == 5) for (int k = 0; k < count; ++k) if (!part[k] && get<std::uint32_t>(node + 0x20) == tag(all[k].name)) { part[k] = node; ++found; }
        node = at32(at32(node + 8));
    }
    if (found != count) { std::snprintf(where_note, sizeof where_note, "%d of %d effects", found, count); return false; }
    for (int shift = -0x40; shift <= 0x140; shift += 4) {
        bool fits = true;
        for (int k = 0; k < count && fits; ++k) {
            std::uintptr_t const q = part[k] + static_cast<std::uintptr_t>(all[k].at + shift);
            fits = can_read(q, 0x20) && get<std::uint32_t>(q) == 0xC01 && std::fabs(get<float>(q + 0x18) - all[k].y) < 0.00001f && get<float>(q + 0x1C) == 0.0f && (get<float>(q + 0x14) == 0.0f || get<float>(q + 0x14) == -6.0f)
                && !IsBadWritePtr(reinterpret_cast<void*>(q), 0x20);
        }
        if (!fits) continue;
        for (int k = 0; k < count; ++k) std::memcpy(reinterpret_cast<void*>(part[k] + static_cast<std::uintptr_t>(all[k].at + shift) + 0x14), &x, 4);
        return true;
    }
    int at = std::snprintf(where_note, sizeof where_note, "rng4:");
    for (std::uintptr_t o = 0x30; o < 0x150 && can_read(part[0] + o, 4) && at < 860; o += 4) at += std::snprintf(where_note + at, sizeof where_note - static_cast<std::size_t>(at), " %x", get<std::uint32_t>(part[0] + o));
    return false;
}
int ALIGN __cdecl lua_trim(lua_State* L) {
    auto no = [&](char const* why) { L_.pushnil(L); L_.pushstring(L, why); return 2; };
    static char text[160]; std::uint32_t seen[4] = {};
    auto odd = [&](int where) { std::snprintf(text, sizeof text, "it's put together in another way (%d: %08x %08x %08x %08x)", where, seen[0], seen[1], seen[2], seen[3]); return no(text); };
    char const* why = ""; std::uintptr_t const node = loaded(56756, why);
    if (!node) return no(why);
    struct Put { std::uint8_t kind; std::uint16_t wait, lasts; char const* name; };      // kind 5: the movement, 19: the other scene; 5 and 19 only when asked for
    static Put const come[] = {{0x03, 0, 0, "kl00"}, {0x19, 0, 0, ""}, {0x1E, 0, 0, "rng2"}, {0x1E, 0, 0, "fir2"}, {0x02, 0, 40, "fir1"}, {0x02, 20, 40, "fir0"}, {0x02, 0, 10, "rng3"},
        {0x02, 0, 0, "fir2"}, {0x02, 0, 0, "rng2"}, {0x02, 4, 80, "un00"}, {0x02, 0, 32, "rng0"}, {0x02, 36, 62, "dis2"}, {0x19, 14, 0, ""}, {0x02, 0, 60, "bp00"}, {0x05, 0, 0, ""},
        {0x29, 0, 10, "\x80\x80\x80\x80"}, {0x02, 0, 0, "bp03"}, {0x02, 70, 0, "rng4"}, {0x1E, 0, 0, "bp03"}, {0x03, 0, 0, "s004"}};
    static Put const go[] = {{0x03, 0, 0, "kl00"}, {0x07, 0, 330, "\0\0\0\0"}, {0x2E, 0, 330, "\0\0\0\0"}, {0x59, 0, 330, "\0\0\0\0"}, {0x05, 0, 0, ""}, {0x19, 0, 0, ""}, {0x1E, 0, 0, "rng2"}, {0x1E, 0, 0, "fir2"},
        {0x02, 0, 30, "fir1"}, {0x02, 12, 30, "fir0"}, {0x02, 0, 10, "rng3"}, {0x02, 0, 0, "fir2"}, {0x02, 0, 0, "rng2"}, {0x02, 4, 60, "un00"}, {0x02, 0, 32, "rng0"},
        {0x02, 34, 40, "bp00"}, {0x02, 0, 0, "bp03"}, {0x02, 50, 0, "rng4"}, {0x29, 40, 35, "\x80\x80\x80\0"}, {0x1E, 0, 0, "bp03"}, {0x03, 0, 0, "s004"}, {0x01, 290, 0, "\0\0\0\0"}};
    bool const gone = L_.tonumber(L, 1) == 2;
    std::uintptr_t const held = at32(node + 0x14), m = find_part(held, tag("main")), s = find_part(held, tag("s000")), in = find_part(held, tag("s002")), out = find_part(held, tag("klal"));
    if (!m || !s || !in || !out || !find_part(held, tag("s004")) || !find_part(held, tag("kl00"))) return no("a part is missing");
    for (std::uintptr_t q : {m, s, in, out}) if (!can_read(q, 0xC0) || get<std::uint32_t>(q + 0x74) != q + 0xA0 || get<std::uint32_t>(q + 0xA0) != 0x201) return odd(1);
    bool const hushed = get<std::uint32_t>(m + 0xA8) == 0x401, hush = L_.tonumber(L, 1) == 3;
    if ((!hushed && get<std::uint32_t>(m + 0xA8) != 0x403) || get<std::uint32_t>(m + 0xB8) != 0x200) return odd(2);
    seen[0] = get<std::uint32_t>(m + 0xB0); seen[1] = get<std::uint32_t>(s + 0x24); seen[2] = get<std::uint32_t>(in + 0x24); seen[3] = get<std::uint32_t>(out + 0x24);
    std::uint32_t const first = get<std::uint32_t>(m + 0xB0), to = tag(gone ? "klal" : "s002");
    bool const bare = L_.tonumber(L, 2) == 0, ready = first == tag("s002") || first == tag("klal");
    if (L_.tonumber(L, 1) == 0) { if (!ready || hushed) return no("not yet"); L_.pushstring(L, "there"); return 1; }      // (0: only asking)
    char const* const how = L_.tolstring(L, 3, nullptr); bool const moves = how && std::strlen(how) == 4;
    std::uint32_t const ticks = static_cast<std::uint32_t>(std::min(std::max(L_.tonumber(L, 4), 0.0), 320.0));
    double const f = L_.tonumber(L, 5); std::uint32_t const other = f >= 600 && f < 100000 ? static_cast<std::uint32_t>(f) : 0;
    auto const size = [](std::uintptr_t q) { return (get<std::uint32_t>(q + 0x24) >> 7 & 0x7FFFF) * 16; };
    if ((!ready && first != tag("s000") && first != tag("s004"))      // (s004: as 0.43.1 left it. The file stays in the game when the addon is loaded again)
         || size(s) != 464 || size(in) != 848 || size(out) != 592) return odd(3);
    std::uintptr_t steps[40]; int n = 0;
    for (std::uintptr_t q = s + 0xA8; !ready; ) {
        std::uint32_t const w = get<std::uint32_t>(q), words = w >> 8 & 31;
        if ((w & 0xFF) == 0) break;
        if (w >> 13 || (words != 4 && words != 7) || n == 40 || !can_read(q + words * 4, 4)) return odd(4);
        steps[n++] = q; q += words * 4;
    }
    if (!ready && (n != 20 || get<std::uint32_t>(steps[0] + 8) != tag("klal") || get<std::uint32_t>(steps[1] + 8) != tag("pp04") || get<std::uint32_t>(in + 0xB0) != tag("kl00") || get<std::uint32_t>(out + 0xB0) != tag("ina5"))) return odd(5);
    for (std::uintptr_t q : {m, s, in, out}) if (IsBadWritePtr(reinterpret_cast<void*>(q + 0x50), size(q))) return no("can't be written");
    auto const write = [&](std::uintptr_t q, Put const* p, int count) {
        for (int k = 0; k < count; ++k) {
            std::uint32_t const longer = gone && bare && moves && ticks > 135 && p[k].kind == 2 && tag(p[k].name) == tag("rng4") ? ticks - 135 : 0;      // (it's seen until it's up there)
            std::uint32_t const when = (p[k].wait + longer) | static_cast<std::uint32_t>(p[k].lasts) << 16;
            if (p[k].kind == 5) {                        // name, 0, how fast (1, 1), in and out of it in 20 steps, once
                std::uint32_t v[10] = {0xA00u | (moves ? 5u : 1u), moves ? ticks << 16 : 0, moves ? tag(how) : 0, 0, 0x3F800000, 0x3F800000, gone ? 10u : 0u, 0x10014, 0, 0};
                for (int i = 9; i >= 0; --i) put(q + static_cast<std::uintptr_t>(i) * 4, v[i]);
                q += 40; continue;
            }
            bool const shown = p[k].kind == 2 || p[k].kind == 0x1E || (p[k].kind == 3 && k > 0);
            std::uint32_t const kind = (p[k].kind == 0x19 && !other) || (bare && shown) ? 1u : p[k].kind;
            put(q + 4, when); put(q + 8, p[k].kind == 0x19 ? other : tag(p[k].name)); put(q + 12, 0); put(q, 0x400u | kind); q += 16;
        }
        put(q + 4, 0); put(q, 0x200);
    };
    if (!ready) {
        for (int k = 0; k < n; ++k) put(steps[k], (get<std::uint32_t>(steps[k]) & ~0xFFu) | 1);
        put(steps[n - 1] + 4, (get<std::uint32_t>(steps[n - 1] + 4) & 0xFFFF0000u) | 900);
    }
    if (hush) { put(m + 0xA8, 0x401); L_.pushstring(L, "quiet"); return 1; }      // (3: whoever the game loaded it for shows nothing)
    if (gone) write(out + 0xA8, go, sizeof go / sizeof *go); else write(in + 0xA8, come, sizeof come / sizeof *come);
    bool const back = !gone && L_.tonumber(L, 6) != 0;
    behind = portal_at(held, back ? -6.0f : 0.0f) && back;
    put(m + 0xB0, to); put(m + 0xB4, 0); put(m + 0xA8, 0x403);
    L_.pushstring(L, ready ? "there" : "done"); return 1;
}
// The leap itself (od80) is made for a cutscene: he looks the other way and flies off, 20 yalms in all. So its path is laid anew: the same
// rise, looking ahead, an arc, and down on the spot where he stands. Odin and Sleipnir have a path each and keep their distance.
// A movement in memory: frames at +34 (one less than in the file, once the game has loaded it), how fast at +36, then 84 bytes for each bone (number, where its turn and its place are, and what
// they are when they don't change), with the numbers for each frame counted from +3A
constexpr int FRAMES = 39;
constexpr std::uintptr_t RIDER = 0x3A + 168, HORSE = 0x3A + 4620;
static float was_at[2][3][FRAMES], was_turned[2][4]; static bool kept = false;
std::uintptr_t leap_of(std::uintptr_t handle) {
    static std::int32_t const at[2][3] = {{2499, 2538, 2577}, {10611, 10650, 10689}};
    std::uintptr_t node = at32(handle);
    for (int n = 0; node && n < 6000; ++n) {
        if (node % 4 || !can_read(node, 0x40)) return 0;
        if ((get<std::uint32_t>(node + 0x24) & 0x7F) == 0x2B && get<std::uint32_t>(node + 0x20) == tag("od80")) break;
        node = at32(at32(node + 8));
    }
    if (!node || !can_read(node, 0x3A + 10728 * 4) || get<std::uint16_t>(node + 0x32) != 119 || (get<std::uint16_t>(node + 0x34) != FRAMES && get<std::uint16_t>(node + 0x34) != FRAMES - 1) || get<float>(node + 0x36) != 1.0f) return 0;
    for (int b = 0; b < 2; ++b) {
        std::uintptr_t const o = node + (b ? HORSE : RIDER);
        if (get<std::int32_t>(o) != (b ? 55 : 2)) return 0;
        for (int k = 0; k < 4; ++k) if ((get<std::uint32_t>(o + 4 + static_cast<std::uintptr_t>(k) * 4) & 0x7FFFFFFF) != 0) return 0;
        for (int k = 0; k < 3; ++k) if (get<std::int32_t>(o + 36 + static_cast<std::uintptr_t>(k) * 4) != at[b][k]) return 0;
    }
    return node;
}
std::uintptr_t place(std::uintptr_t node, int b, int k, int f) { return node + 0x3A + static_cast<std::uintptr_t>(get<std::int32_t>(node + (b ? HORSE : RIDER) + 36 + static_cast<std::uintptr_t>(k) * 4) + f) * 4; }
void putf(std::uintptr_t at, float v) { std::memcpy(reinterpret_cast<void*>(at), &v, 4); }
bool lay_path(std::uintptr_t handle) {
    std::uintptr_t const node = leap_of(handle);
    if (!node || IsBadWritePtr(reinterpret_cast<void*>(node + 0x3A), 10728 * 4)) return false;
    if (get<float>(node + RIDER + 32) == 1.0f) return true;                // (done already)
    if (get<float>(node + RIDER + 24) != 1.0f || get<float>(node + HORSE + 24) != 1.0f) return false;
    for (int b = 0; b < 2; ++b) {
        for (int k = 0; k < 3; ++k) for (int f = 0; f < FRAMES; ++f) was_at[b][k][f] = get<float>(place(node, b, k, f));
        for (int k = 0; k < 4; ++k) was_turned[b][k] = get<float>(node + (b ? HORSE : RIDER) + 20 + static_cast<std::uintptr_t>(k) * 4);
    }
    kept = true;
    float const stand = -2.32f, fast = 0.57f; int const free = 17, land = 36;     // (down is +; 5.8 is under the ground)
    float const air = land - free, pull = 2 * (stand - was_at[0][1][free] + fast * air) / (air * air);     // thrown up as fast as he came out, then he falls
    for (int f = 0; f < FRAMES; ++f) {
        // as fast forward as in the cutscene at first, at 0.6 of its size, then on at that speed; he slows down as he lands. 8 yalms from a
        // portal behind him, or less than 3 when that can't be moved
        float const u0 = static_cast<float>(f - free), last = FRAMES - 1 - free, slow = 5, v = 0.33f;
        auto const gone_by = [&](float u) { return 0.6f * (was_at[0][2][free] - was_at[0][2][0]) + v * (u <= last - slow ? u : last - slow + (u - (last - slow)) * (1 - (u - (last - slow)) / (2 * slow))); };
        float const far_ = f <= free ? 0.6f * (was_at[0][2][f] - was_at[0][2][0]) : gone_by(u0);
        float const t = static_cast<float>(std::max(f - 5, 0)) / (FRAMES - 1 - 5);
        float const z = behind ? -0.4f + gone_by(last) - far_ : -0.4f + 2.8f * (1 - t * t * (3 - 2 * t));
        float y = stand;
        if (f <= free) y = was_at[0][1][f];
        else if (f < land) { float const u = static_cast<float>(f - free); y = was_at[0][1][free] - fast * u + pull * u * u / 2; }
        float const d[3] = {was_at[1][0][f] - was_at[0][0][f], was_at[1][1][f] - was_at[0][1][f], was_at[1][2][f] - was_at[0][2][f]};
        putf(place(node, 0, 0, f), 0); putf(place(node, 0, 1, f), y); putf(place(node, 0, 2, f), z);
        putf(place(node, 1, 0, f), -d[0]); putf(place(node, 1, 1, f), y + d[1]); putf(place(node, 1, 2, f), z - d[2]);
    }
    for (int b = 0; b < 2; ++b) for (int k = 0; k < 4; ++k) putf(node + (b ? HORSE : RIDER) + 20 + static_cast<std::uintptr_t>(k) * 4, k == 3 ? 1.0f : 0.0f);
    return true;
}
void path_back(std::uintptr_t handle) {
    std::uintptr_t const node = kept ? leap_of(handle) : 0;
    if (!node || get<float>(node + RIDER + 32) != 1.0f || IsBadWritePtr(reinterpret_cast<void*>(node + 0x3A), 10728 * 4)) return;
    for (int b = 0; b < 2; ++b) {
        for (int k = 0; k < 3; ++k) for (int f = 0; f < FRAMES; ++f) putf(place(node, b, k, f), was_at[b][k][f]);
        for (int k = 0; k < 4; ++k) putf(node + (b ? HORSE : RIDER) + 20 + static_cast<std::uintptr_t>(k) * 4, was_turned[b][k]);
    }
}
// plays(file) -> 'times the whole of it is in use, times its beginning is' | nil, 'not loaded'. The game counts both up when it starts to play
// something from a file, and down when that has ended
int ALIGN __cdecl lua_plays(lua_State* L) {
    auto no = [&](char const* why) { L_.pushnil(L); L_.pushstring(L, why); return 2; };
    char const* why = ""; std::uintptr_t const node = loaded(static_cast<std::uint32_t>(L_.tonumber(L, 1)), why);
    if (!node) return no(why);
    std::uintptr_t const m = find_part(at32(node + 0x14), tag("main"));
    if (!m) return no("not loaded");                         // (or not all of it yet)
    char s[40]; std::snprintf(s, sizeof s, "%u %u", get<std::uint16_t>(node + 0x18) & 0x7FFFu, get<std::uint16_t>(m + 0x18) & 0x7FFFu);
    L_.pushstring(L, s); return 1;
}
int ALIGN __cdecl lua_jump(lua_State* L) {
    auto no = [&](char const* why) { L_.pushnil(L); L_.pushstring(L, why); return 2; };
    char const* why = ""; std::uintptr_t const node = loaded(56758, why);
    if (!node) return no(why);
    std::uintptr_t const held = at32(node + 0x14), s = find_part(held, tag("s000")); std::uintptr_t m = find_part(held, tag("s001")), named = find_part(held, tag("main"));
    bool const on = L_.tonumber(L, 1) != 0;
    if (!on) { if (named && !IsBadWritePtr(reinterpret_cast<void*>(named + 0x20), 4)) put(named + 0x20, tag("s001")); path_back(held); L_.pushstring(L, "done"); return 1; }
    if (named) { L_.pushstring(L, "there"); return 1; }
    if (!m || !s || !can_read(m, 0xD0) || !can_read(s, 0x1F8)) return no("a part is missing");
    auto const is = [](std::uintptr_t q, std::uint32_t w, char const* name) { return (get<std::uint32_t>(q) & ~0xFFu) == (w & ~0xFFu) && get<std::uint32_t>(q + 8) == tag(name); };
    if (!is(m + 0xA8, 0x403, "s000") || !is(m + 0xB8, 0x403, "s000") || !is(s + 0xB8, 0x402, "fls0") || !is(s + 0x118, 0x402, "fira") || !is(s + 0x148, 0xA05, "od80") || get<std::uint32_t>(s + 0x1E0) != 0x429 || get<std::uint32_t>(s + 0x1F0) != 0x200) return no("it's put together in another way");
    if (IsBadWritePtr(reinterpret_cast<void*>(m), 0xD0) || IsBadWritePtr(reinterpret_cast<void*>(s), 0x1F8)) return no("can't be written");
    static std::uint32_t const soon[] = {2, 4, 2, 2, 2, 1, 1};       // (30, 8, 16, 6, 4, 5, 1 before he leaps)
    for (int k = 0; k < 7; ++k) { std::uintptr_t const q = s + 0xB8 + static_cast<std::uintptr_t>(k) * 16; put(q + 4, (get<std::uint32_t>(q + 4) & 0xFFFF0000u) | soon[k]); }
    // how long all of it lasts (the game stretches it to that), and 24 steps to come to rest at the end
    bool const laid = lay_path(held);
    put(s + 0x148 + 4, (laid ? 108u : 42u) << 16); put(s + 0x148 + 28, laid ? 0x10018 : 0x1001C);
    put(s + 0x1E0 + 8, 0x80808080);
    put(m + 0xA8 + 4, 0); put(m + 0xB8, 0x401); put(m + 0x20, tag("main"));
    static char said[940]; std::snprintf(said, sizeof said, "on the spot, %s", where_note);
    L_.pushstring(L, !laid ? "the old way" : behind ? "done" : said); return 1;
}
// The game's sounds (.spw, "SeWave"): kind 0 is ADPCM, 1 is plain. (As in the FFXI Sound Browser.)
int ALIGN __cdecl lua_wav(lua_State* L) {
    auto no = [&](char const* why) { L_.pushnil(L); L_.pushstring(L, why); return 2; };
    char const *from = L_.tolstring(L, 1, nullptr), *to = L_.tolstring(L, 2, nullptr);
    if (!from || !to) return no("no file");
    FILE* f = std::fopen(from, "rb");
    if (!f) return no("there's no such sound");
    std::fseek(f, 0, SEEK_END); long const all = std::ftell(f); std::fseek(f, 0, SEEK_SET);
    std::vector<unsigned char> d(all > 0 && all < 40000000 ? static_cast<std::size_t>(all) : 0);
    std::size_t const got = d.empty() ? 0 : std::fread(d.data(), 1, d.size(), f); std::fclose(f);
    if (got < 48 || got != d.size() || std::memcmp(d.data(), "SeWave", 6) != 0) return no("that isn't a sound");
    auto const u = [&](std::size_t o) { std::uint32_t v; std::memcpy(&v, d.data() + o, 4); return v; };
    std::uint32_t const kind = u(12), n = u(20), start = u(36); std::uint32_t rate = (u(28) + u(32)) & 0x7FFFFFFF;
    std::size_t const ch = d[42] ? d[42] : 1, align = d[44] ? d[44] : 16;
    if (!rate) rate = 44100;
    if (rate > 192000 || ch > 2 || start >= d.size() || align < 2) return no("that sound can't be read");
    std::vector<std::int16_t> pcm;
    if (kind == 1) { std::size_t const c = std::min<std::size_t>(std::size_t(n) * ch, (d.size() - start) / 2); pcm.resize(c); std::memcpy(pcm.data(), d.data() + start, c * 2); }
    else if (kind == 0) {
        static int const coef[5][2] = {{0, 0}, {60, 0}, {115, -52}, {98, -55}, {122, -60}};
        std::size_t const fs = align / 2 + 1, blocks = std::min<std::size_t>(n, (d.size() - start) / (fs * ch));
        pcm.assign(blocks * (fs - 1) * 2 * ch, 0);
        for (std::size_t c = 0; c < ch; ++c) {
            int h1 = 0, h2 = 0; std::size_t k = c;
            for (std::size_t b = 0; b < blocks; ++b) {
                unsigned char const* o = d.data() + start + (b * ch + c) * fs; int const* q = coef[o[0] >> 4 < 5 ? o[0] >> 4 : 0]; int const sh = o[0] & 15;
                for (std::size_t i = 1; i < fs; ++i) for (int z = 0; z < 8; z += 4) {
                    int x = o[i] >> z & 15; if (x > 7) x -= 16;
                    int v = ((x * 4096) >> sh) + (h1 * q[0] + h2 * q[1]) / 64; v = v > 32767 ? 32767 : v < -32768 ? -32768 : v;
                    pcm[k] = static_cast<std::int16_t>(v); k += ch; h2 = h1; h1 = v;
                }
            }
        }
    } else return no("that one is scrambled");
    if (pcm.empty()) return no("that sound is empty");
    std::uint32_t const bytes = static_cast<std::uint32_t>(pcm.size() * 2); unsigned char h[44]; std::memcpy(h, "RIFF....WAVEfmt ....................data....", 44);
    auto const w = [&](int o, std::uint32_t v, int c) { std::memcpy(h + o, &v, static_cast<std::size_t>(c)); };
    w(4, 36 + bytes, 4); w(16, 16, 4); w(20, 1, 2); w(22, static_cast<std::uint32_t>(ch), 2); w(24, rate, 4); w(28, rate * static_cast<std::uint32_t>(ch) * 2, 4); w(32, static_cast<std::uint32_t>(ch) * 2, 2); w(34, 16, 2); w(40, bytes, 4);
    FILE* g = std::fopen(to, "wb");
    if (!g) return no("the file can't be written");
    bool const fine = std::fwrite(h, 1, 44, g) == 44 && std::fwrite(pcm.data(), 1, bytes, g) == bytes;
    if (std::fclose(g) != 0 || !fine) { std::remove(to); return no("the file can't be written"); }
    char t[24]; std::snprintf(t, sizeof t, "%.1f", static_cast<double>(pcm.size() / ch) / rate); L_.pushstring(L, t); return 1;
}
}
extern "C" __declspec(dllexport) int ALIGN __cdecl luaopen__DressCast15(lua_State* L) {
    for (char const* host : {"LuaCore.dll", "lua51.dll", "lua5.1.dll"}) {
        HMODULE const m = GetModuleHandleA(host);
        if (!m) continue;
#define BIND(f) L_.f = reinterpret_cast<decltype(L_.f)>(reinterpret_cast<void*>(GetProcAddress(m, "lua_" #f)))
        BIND(createtable); BIND(pushcclosure); BIND(setfield); BIND(pushstring); BIND(pushnil); BIND(gettop); BIND(tonumber); BIND(tolstring);
#undef BIND
        if (!L_.createtable || !L_.pushcclosure || !L_.setfield || !L_.pushstring || !L_.pushnil || !L_.tonumber || !L_.tolstring) continue;
        L_.createtable(L, 0, 6);
        L_.pushcclosure(L, lua_check, 0); L_.setfield(L, -2, "check");
        L_.pushcclosure(L, lua_blue, 0); L_.setfield(L, -2, "blue");
        L_.pushcclosure(L, lua_arrive, 0); L_.setfield(L, -2, "arrive");
        L_.pushcclosure(L, lua_trim, 0); L_.setfield(L, -2, "trim");
        L_.pushcclosure(L, lua_plays, 0); L_.setfield(L, -2, "plays");
        L_.pushcclosure(L, lua_jump, 0); L_.setfield(L, -2, "jump");
        L_.pushcclosure(L, lua_wav, 0); L_.setfield(L, -2, "wav");
        return 1;
    }
    return 0;
}
BOOL WINAPI DllMain(HINSTANCE, DWORD, LPVOID) { return TRUE; }
