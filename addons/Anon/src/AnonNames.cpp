/*
    _AnonNames - shows other names over heads, in the target bar and in the party list, for the Anon addon.
    Copyright (c) 2026, Draylo. BSD 3-Clause.

    Held (the usual way): the names in the game's memory stay changed, so there's no moment when a real one can be drawn.
    Frame: they're changed right before the game draws a frame and put back after it (Anon calls out() once a frame);
    the game sometimes reads a name in between, and the real one flashes. Nothing is sent anywhere.

    It shares the game's draw hook through Broguypal's SceneHook (BSD 3-Clause); how to find the list of characters in
    memory is from TargetRing (Copyright (c) 2026, Broguypal, BSD 3-Clause).
*/
#define WIN32_LEAN_AND_MEAN
#include <algorithm>
#include <windows.h>
#include "SceneHook.h"

#include <cstdint>
#include <cstdio>
#include <cstring>
#include <string>
#include <unordered_map>
#include <unordered_set>
#include <vector>

namespace {

using lua_State = struct lua_State;
using lua_CFunction = int(__cdecl*)(lua_State*);
struct LuaApi {
    void(__cdecl* createtable)(lua_State*, int, int);
    void(__cdecl* pushcclosure)(lua_State*, lua_CFunction, int);
    void(__cdecl* setfield)(lua_State*, int, char const*);
    void(__cdecl* pushstring)(lua_State*, char const*);
    int(__cdecl* gettop)(lua_State*);
    double(__cdecl* tonumber)(lua_State*, int);
    char const*(__cdecl* tolstring)(lua_State*, int, std::size_t*);
};
LuaApi L_ {};

constexpr DWORD kFirstPlayer = 0x400, kLastPlayer = 0x6FF;   // players are always here, NPCs and pets never
constexpr std::uintptr_t kEntityIndex = 0x74, kEntityId = 0x78, kEntityName = 0x7C;
constexpr int kName = 16;                                    // 15 letters and the closing zero
constexpr std::uintptr_t kPartyId = 18;                      // in the party list a name is followed by the character's id

enum Mode { Off = 0, Frame = 1, Hold = 2 };

struct Shown { std::string shown; DWORD id; };               // id: only for you and your party
struct Put {                                                 // a name that's changed right now
    std::uintptr_t at;
    DWORD index;                                             // the character's place in the game's list, 0 = fixed memory
    unsigned char real[kName];
    unsigned char fake[kName];
    int bytes;
    bool brief;                                              // only while drawing, whatever the mode
};

CRITICAL_SECTION g_lock;
std::unordered_map<std::string, Shown> g_names;
std::unordered_set<std::string> g_fakes, g_unknown;
struct Owner { std::string real; DWORD id; bool cut; };
std::unordered_map<std::string, Owner> g_back;               // a shown name, or one cut to the length of the real one -> whose it is
bool g_back_old = true;
std::vector<Put> g_put;
std::string g_self;                                          // your own real name (from Anon)
std::unordered_map<std::string, int> g_pause;               // (7) real names left in the game's own tables for a few frames
std::vector<std::uintptr_t> g_places;                        // where party names were found in the game's own memory
std::size_t g_sweep_at = 0;
volatile LONG g_mode = Off;
unsigned long g_self_over = 0;                               // (9) how often the game wrote another name over yours in the party list
std::string g_self_last;                                     // and what it wrote last
int g_quiet = 0;                                             // frames since Anon was last heard from
unsigned long g_frames = 0, g_changed = 0;
bool g_hooked = false;
std::uintptr_t g_array = 0;
SceneBus* g_bus = nullptr;
scenehook_stub_fn g_next = nullptr;
char g_status[192] = "not started";

bool can_write(std::uintptr_t at, std::size_t n) { return at > 0xFFFF && !IsBadWritePtr(reinterpret_cast<void*>(at), n); }
bool can_read(std::uintptr_t at, std::size_t n) { return at > 0xFFFF && !IsBadReadPtr(reinterpret_cast<void const*>(at), n); }
DWORD word(std::uintptr_t at) { DWORD v; std::memcpy(&v, reinterpret_cast<void const*>(at), 4); return v; }

int name_length(unsigned char const* p) {                    // a player's name: a capital and small letters, 3 to 15
    if (p[0] < 'A' || p[0] > 'Z') return 0;
    int n = 1;
    while (n < kName && p[n] >= 'a' && p[n] <= 'z') ++n;
    return n < kName && p[n] == 0 && n >= 3 ? n : 0;
}

// ---- the list of characters: mov edx,[esi+0xC] / mov eax,[edx+ebp] / mov eax,[eax*4+list]
std::uintptr_t find_array() {
    static unsigned char const pattern[] = {0x8B, 0x56, 0x0C, 0x8B, 0x04, 0x2A, 0x8B, 0x04, 0x85};
    auto const base = reinterpret_cast<std::uintptr_t>(GetModuleHandleA("FFXiMain.dll"));
    if (!base) return 0;
    auto const* nt = reinterpret_cast<IMAGE_NT_HEADERS32 const*>(base + reinterpret_cast<IMAGE_DOS_HEADER const*>(base)->e_lfanew);
    auto const* s = IMAGE_FIRST_SECTION(nt);
    for (unsigned i = 0; i < nt->FileHeader.NumberOfSections; ++i, ++s) {
        if (!(s->Characteristics & IMAGE_SCN_MEM_EXECUTE)) continue;
        std::uintptr_t const start = base + s->VirtualAddress;
        std::size_t const span = s->Misc.VirtualSize;
        if (span < 32 || !can_read(start, span)) continue;
        auto const* b = reinterpret_cast<unsigned char const*>(start);
        for (std::size_t o = 0; o + sizeof(pattern) + 4 <= span; ++o) {
            if (b[o] == 0x8B && std::memcmp(b + o, pattern, sizeof(pattern)) == 0) {
                std::uintptr_t const list = word(start + o + sizeof(pattern));
                return can_read(list, 0x900 * 4) ? list : 0;
            }
        }
    }
    return 0;
}

// ---- changing and putting back
void put_at(std::uintptr_t at, DWORD index, int real_len, int room, std::string const& shown, bool brief) {
    Put p {};
    p.at = at; p.index = index; p.brief = brief;
    std::memcpy(p.real, reinterpret_cast<void const*>(at), static_cast<std::size_t>(room) + 1);
    int const n = static_cast<int>(shown.size()) < room ? static_cast<int>(shown.size()) : room;
    p.bytes = (n > real_len ? n : real_len) + 1;
    std::memcpy(p.fake, shown.data(), static_cast<std::size_t>(n));
    if (std::memcmp(p.real, p.fake, static_cast<std::size_t>(p.bytes)) == 0) return;
    std::memcpy(reinterpret_cast<void*>(at), p.fake, static_cast<std::size_t>(p.bytes));
    g_put.push_back(p);
}
bool still_there(Put const& p) {                             // the same spot, with what we wrote
    if (p.index) {
        if (!can_read(g_array + p.index * 4, 4) || word(g_array + p.index * 4) + kEntityName != p.at) return false;
    }
    return can_write(p.at, static_cast<std::size_t>(p.bytes))
        && std::memcmp(reinterpret_cast<void const*>(p.at), p.fake, static_cast<std::size_t>(p.bytes)) == 0;
}
void restore(Put const& p) { if (still_there(p)) std::memcpy(reinterpret_cast<void*>(p.at), p.real, static_cast<std::size_t>(p.bytes)); }
void own_over(Put const& p) {                                // (9) counted for //anon status
    if (p.index || g_self.empty() || g_self != reinterpret_cast<char const*>(p.real) || !can_read(p.at, kName + 6)) return;
    auto const own = g_names.find(g_self);
    if (own == g_names.end() || !own->second.id || word(p.at + kPartyId) != own->second.id) return;
    auto const* b = reinterpret_cast<unsigned char const*>(p.at);
    int const n = name_length(b);
    if (!n) return;
    ++g_self_over;
    g_self_last.assign(reinterpret_cast<char const*>(b), static_cast<std::size_t>(n));
}
void put_back() { for (Put const& p : g_put) restore(p); g_put.clear(); }
bool changed(std::uintptr_t at) { for (Put const& p : g_put) if (p.at == at) return true; return false; }
void put_back_brief() {
    std::size_t k = 0;
    for (Put const& p : g_put) if (p.brief) restore(p);
    for (std::size_t i = 0; i < g_put.size(); ++i) if (!g_put[i].brief) g_put[k++] = g_put[i];
    g_put.resize(k);
}

// The game makes copies of a shown name itself: from a message of the server, or from a place where it's changed right now,
// and there it can be cut ("Jabb" for Jabba, if the real name has four letters). Those aren't new people.
// id: of the character there, 0 = not known
Owner const* owner(std::string const& name, DWORD id) {
    if (g_back_old) {
        g_back_old = false; g_back.clear();
        for (auto const& kv : g_names) if (kv.second.shown != kv.first) g_back[kv.second.shown] = {kv.first, kv.second.id, false};
        for (auto const& kv : g_names) if (kv.second.shown.size() > kv.first.size()) {
            std::string const cut = kv.second.shown.substr(0, kv.first.size());
            if (!g_names.count(cut)) g_back.emplace(cut, Owner {kv.first, kv.second.id, true});
        }
    }
    auto const it = g_back.find(name);
    if (it == g_back.end()) return nullptr;
    Owner const& o = it->second;
    if (o.id && id && o.id != id) return nullptr;            // someone who is really called that
    if (o.cut && (!o.id || !id)) return nullptr;             // (cut: only if it's certain)
    return &o;
}
// (6) The real name for the id beside a name in the party list, whatever name is there now: also old shown names, from
// another set of names (after a crash, or "new"), that no shown name of now matches.
bool by_id(DWORD id, std::string const& here, Owner& o) {
    if (!id || id >= 0x1000000) return false;
    for (auto const& kv : g_names) if (kv.second.id == id) {
        if (kv.first == here) return false;
        o = Owner {kv.first, id, false};
        return true;
    }
    return false;
}
bool name_like(std::uintptr_t at) {                          // 3 to 15 letters, capital first, then the end
    if (!can_read(at, kName)) return false;
    auto const* b = reinterpret_cast<unsigned char const*>(at);
    if (b[0] < 'A' || b[0] > 'Z') return false;
    int i = 1;
    while (i < kName && b[i] >= 'a' && b[i] <= 'z') ++i;
    return i >= 3 && i < kName && b[i] == 0;
}
void put_known(std::uintptr_t at, DWORD index, int now, Owner const& o, std::string const& shown) {      // what goes back later is the real name
    Put p {};
    p.at = at; p.index = index;
    std::memcpy(p.real, o.real.data(), o.real.size());
    std::memcpy(p.fake, shown.data(), shown.size());
    int const n = static_cast<int>(std::max(shown.size(), o.real.size()));
    p.bytes = (n > now ? n : now) + 1;
    std::memcpy(reinterpret_cast<void*>(at), p.fake, static_cast<std::size_t>(p.bytes));
    g_put.push_back(p);
}
void change_players() {
    if (!g_array) return;
    auto const* list = reinterpret_cast<DWORD const*>(g_array);
    bool done[kLastPlayer + 1] {};                           // changed already (a shown name can be someone's real one too)
    for (Put const& p : g_put) if (p.index <= kLastPlayer) done[p.index] = true;
    for (DWORD i = kFirstPlayer; i <= kLastPlayer; ++i) {
        std::uintptr_t const e = list[i];
        if (done[i] || !e || !can_write(e + kEntityIndex, 0x20) || (word(e + kEntityIndex) & 0xFFFF) != i) continue;
        auto const* name = reinterpret_cast<unsigned char const*>(e + kEntityName);
        int const n = name_length(name);
        if (!n) continue;
        std::string const real(reinterpret_cast<char const*>(name), static_cast<std::size_t>(n));
        auto const it = g_names.find(real);
        if (it != g_names.end()) { put_at(e + kEntityName, i, n, kName - 1, it->second.shown, false); continue; }
        if (Owner const* const o = owner(real, word(e + kEntityId))) { put_known(e + kEntityName, i, n, *o, g_names[o->real].shown); continue; }
        if (g_fakes.count(real)) continue;
        if (g_unknown.size() < 256) g_unknown.insert(real);  // new here: Anon gives it a name within a frame
        put_at(e + kEntityName, i, n, kName - 1, std::string("Adventurer").substr(0, static_cast<std::size_t>(n)), false);
    }
}

// Your party's names are also kept in the game's fixed memory (the party list reads them there). A piece of it is looked
// through every frame, about once a second all of it.
void sweep() {
    auto const base = reinterpret_cast<std::uintptr_t>(GetModuleHandleA("FFXiMain.dll"));
    if (!base) return;
    struct Needle { char const* s; std::size_t n; };
    std::vector<Needle> by_letter[26];
    bool any = false;
    for (auto const& kv : g_names) if (kv.second.id) { by_letter[kv.first[0] - 'A'].push_back({kv.first.c_str(), kv.first.size() + 1}); any = true; }
    owner("", 0);
    for (auto const& kv : g_back) if (kv.second.id) by_letter[kv.first[0] - 'A'].push_back({kv.first.c_str(), kv.first.size() + 1});
    if (!any) return;
    std::vector<DWORD> ids;                                  // (6) and by the id beside the name, whatever the name is now
    for (auto const& kv : g_names) if (kv.second.id && kv.second.id < 0x1000000) ids.push_back(kv.second.id);
    auto const* nt = reinterpret_cast<IMAGE_NT_HEADERS32 const*>(base + reinterpret_cast<IMAGE_DOS_HEADER const*>(base)->e_lfanew);
    auto const* s = IMAGE_FIRST_SECTION(nt);
    std::size_t skip = g_sweep_at;
    constexpr std::size_t kPiece = 0x10000;
    for (unsigned i = 0; i < nt->FileHeader.NumberOfSections; ++i, ++s) {
        if (!(s->Characteristics & IMAGE_SCN_MEM_WRITE)) continue;
        std::size_t const span = s->Misc.VirtualSize;
        if (skip >= span) { skip -= (span + kPiece - 1) / kPiece * kPiece; continue; }
        std::uintptr_t const start = base + s->VirtualAddress + skip;
        std::size_t const len = span - skip < kPiece ? span - skip : kPiece;
        g_sweep_at += kPiece;
        if (!can_read(start, len)) return;
        auto const* b = reinterpret_cast<unsigned char const*>(start);
        std::size_t const over = span - skip - len < 32 ? span - skip - len : 32;   // a name may run on into the next piece
        std::size_t const all = len + (over && can_read(start + len, over) ? over : 0);
        for (std::size_t o = 0; o < len; ++o) {
            unsigned const c = static_cast<unsigned>(b[o]) - 'A';
            if (c >= 26 || by_letter[c].empty()) continue;
            for (Needle const& q : by_letter[c]) {
                if (o + q.n > all || std::memcmp(b + o, q.s, q.n) != 0) continue;
                bool have = false;
                for (std::uintptr_t const p : g_places) if (p == start + o) have = true;
                if (!have && g_places.size() < 400) g_places.push_back(start + o);
            }
        }
        for (std::size_t o = kPartyId; o + 4 <= all; ++o) {
            DWORD v; std::memcpy(&v, b + o, 4);
            bool hit = false;
            for (DWORD const id : ids) if (v == id) { hit = true; break; }
            if (!hit) continue;
            std::uintptr_t const at = start + o - kPartyId;
            if (!name_like(at)) continue;
            bool have = false;
            for (std::uintptr_t const p : g_places) if (p == at) have = true;
            if (!have && g_places.size() < 400) g_places.push_back(at);
        }
        return;
    }
    g_sweep_at = 0;                                          // all of it done: from the top
}
bool empty_after(std::uintptr_t at, int n) {                 // nothing but zeros from the end of the name to the end of its place
    auto const* b = reinterpret_cast<unsigned char const*>(at);
    for (int i = n; i < kName; ++i) if (b[i]) return false;
    return true;
}
void change_fixed() {
    for (std::uintptr_t const at : g_places) {
        if (changed(at) || !can_write(at, kName + 6)) continue;
        auto const* name = reinterpret_cast<unsigned char const*>(at);
        int const n = name_length(name);
        if (!n) continue;
        std::string const here(reinterpret_cast<char const*>(name), static_cast<std::size_t>(n));
        auto const it = g_names.find(here);
        if (it == g_names.end()) {                           // (a copy of a shown name: only where the id beside it says whose it is)
            if (Owner const* const o = owner(here, word(at + kPartyId))) { if (word(at + kPartyId) == o->id && o->id && !g_pause.count(o->real)) put_known(at, 0, n, *o, g_names[o->real].shown); }
            else { Owner o2; if (by_id(word(at + kPartyId), here, o2) && !g_pause.count(o2.real)) put_known(at, 0, n, o2, g_names[o2.real].shown); }
            continue;
        }
        if (g_pause.count(here)) continue;                   // (7) left real for a moment: the game is reading a command with it
        bool const party = it->second.id && word(at + kPartyId) == it->second.id;
        // (4) your own name is yours wherever it is: held there too, not only while drawing (the party list read your own
        // name from such a place, in between, and it flickered), but still never past the end of the real name
        bool const self = !g_self.empty() && it->first == g_self;
        // (9) and in full where there's room: the game copies your name from such a place into the party list. Cut there, it kept
        // putting "Johnsmi" over "Johnsmith", and programs that go by the name in the party list took each change for
        // another character and set you idle: you stopped fighting. A place for a name always has room for 15 letters and the
        // zero, so the rest of it is empty; if it isn't, it's something else and stays cut.
        bool const whole = party || (self && empty_after(at, n));
        put_at(at, 0, n, whole ? kName - 1 : n, it->second.shown, !party && !self);   // elsewhere, never past the end of the real name
    }
}

// Whatever is left of shown names becomes the real ones again. -> how many
int mend() {
    put_back();
    int count = 0;
    auto fix = [&](std::uintptr_t at, int now, Owner const& o) {
        char b[kName] {};
        std::memcpy(b, o.real.data(), o.real.size());
        std::memcpy(reinterpret_cast<void*>(at), b, (static_cast<int>(o.real.size()) > now ? o.real.size() : static_cast<std::size_t>(now)) + 1);
        ++count;
    };
    if (!g_array) g_array = find_array();
    if (g_array) for (DWORD i = kFirstPlayer; i <= kLastPlayer; ++i) {
        std::uintptr_t const e = word(g_array + i * 4);
        if (!e || !can_write(e + kEntityIndex, 0x20) || (word(e + kEntityIndex) & 0xFFFF) != i) continue;
        auto const* name = reinterpret_cast<unsigned char const*>(e + kEntityName);
        int const n = name_length(name);
        std::string const here(reinterpret_cast<char const*>(name), static_cast<std::size_t>(n));
        if (!n || g_names.count(here)) continue;
        if (Owner const* const o = owner(here, word(e + kEntityId))) fix(e + kEntityName, n, *o);
        else { Owner o2; if (by_id(word(e + kEntityId), here, o2)) fix(e + kEntityName, n, o2); }   // (8) any leftover, cut short or old:
    }                                                                                             // the id is theirs, the name isn't
    g_sweep_at = 0;
    for (int i = 0; i < 4096; ++i) { sweep(); if (!g_sweep_at) break; }
    for (std::uintptr_t const at : g_places) {
        if (!can_write(at, kName + 6)) continue;
        auto const* name = reinterpret_cast<unsigned char const*>(at);
        int const n = name_length(name);
        std::string const here(reinterpret_cast<char const*>(name), static_cast<std::size_t>(n));
        if (!n || g_names.count(here)) continue;
        if (Owner const* const o = owner(here, word(at + kPartyId))) { if (o->id && word(at + kPartyId) == o->id) fix(at, n, *o); }
        else { Owner o2; if (by_id(word(at + kPartyId), here, o2)) fix(at, n, o2); }
    }
    return count;
}

void before_frame() {
    EnterCriticalSection(&g_lock);
    ++g_frames;
    LONG const mode = g_mode;
    if (mode != Off) {
        if (++g_quiet > 300) { put_back(); g_mode = Off; std::snprintf(g_status, sizeof(g_status), "stopped: Anon went quiet"); }
        else {
            if (mode == Frame) put_back();                   // (if out() didn't come)
            else {                                           // held: forget the ones that changed or left
                put_back_brief();
                std::size_t k = 0;
                for (std::size_t i = 0; i < g_put.size(); ++i) { if (still_there(g_put[i])) g_put[k++] = g_put[i]; else own_over(g_put[i]); }
                g_put.resize(k);
            }
            sweep();
            change_players();
            change_fixed();
            for (auto i = g_pause.begin(); i != g_pause.end();) { if (--i->second <= 0) i = g_pause.erase(i); else ++i; }
            g_changed = static_cast<unsigned long>(g_put.size());
        }
    }
    LeaveCriticalSection(&g_lock);
}
void SCENEHOOK_ALIGN_STACK __fastcall front(void* renderer, void* unused) {
    if (g_mode != Off) before_frame();
    g_next(renderer, unused);
}

// SceneHook calls its trampoline to draw the scene and the addons after it. This goes in front of the trampoline, once,
// and stays (the DLL is pinned), so it doesn't matter which addons come and go.
bool hook() {
    if (g_hooked) return true;
    g_array = find_array();
    if (!g_array) { std::snprintf(g_status, sizeof(g_status), "the list of characters wasn't found (game updated?)"); return false; }
    g_bus = scenehook_attach();
    if (!g_bus) { std::snprintf(g_status, sizeof(g_status), "no scene hook"); return false; }
    if (!scenehook_ensure_hook(g_bus)) { std::snprintf(g_status, sizeof(g_status), "%s", g_bus->status); return false; }
    HMODULE self = nullptr;
    if (!GetModuleHandleExA(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_PIN,
            reinterpret_cast<char const*>(&front), &self)) {
        std::snprintf(g_status, sizeof(g_status), "could not stay loaded");
        return false;
    }
    g_next = g_bus->trampoline;
    MemoryBarrier();
    g_bus->trampoline = &front;
    InterlockedCompareExchangePointer(reinterpret_cast<void* volatile*>(g_bus->owner_ptr),
        reinterpret_cast<void*>(&front), reinterpret_cast<void*>(g_next));   // nobody else drawing: straight to us
    g_hooked = true;
    std::snprintf(g_status, sizeof(g_status), "running");
    return true;
}

// ---- for Anon
std::string text_arg(lua_State* L, int i) {
    std::size_t n = 0;
    char const* s = L_.gettop(L) >= i ? L_.tolstring(L, i, &n) : nullptr;
    return s ? std::string(s, n) : std::string();
}
bool good(std::string const& s) {
    unsigned char b[kName] {};
    if (s.size() >= kName) return false;
    std::memcpy(b, s.data(), s.size());
    return name_length(b) == static_cast<int>(s.size());
}
struct Lock { Lock() { EnterCriticalSection(&g_lock); } ~Lock() { LeaveCriticalSection(&g_lock); } };

// mode(0 off | 1 only while drawing | 2 held) -> status
int SCENEHOOK_ALIGN_STACK __cdecl lua_mode(lua_State* L) {
    int const m = static_cast<int>(L_.tonumber(L, 1));
    Lock lock;
    put_back();
    g_quiet = 0;
    g_mode = m != Off && hook() ? (m == Hold ? Hold : Frame) : Off;
    if (g_mode != Off) std::snprintf(g_status, sizeof(g_status), "running");
    L_.pushstring(L, g_status);
    return 1;
}
// out(): the frame is done
int SCENEHOOK_ALIGN_STACK __cdecl lua_out(lua_State*) {
    Lock lock;
    g_quiet = 0;
    if (g_mode == Frame) put_back(); else put_back_brief();
    return 0;
}
// set(real, shown, id): id for you and your party, 0 for anyone else
int SCENEHOOK_ALIGN_STACK __cdecl lua_set(lua_State* L) {
    std::string const real = text_arg(L, 1), shown = text_arg(L, 2);
    DWORD const id = static_cast<DWORD>(L_.tonumber(L, 3));
    if (!good(real) || !good(shown)) return 0;
    Lock lock;
    if (g_mode == Frame) put_back();
    auto const old = g_names.find(real);
    if (old == g_names.end() || old->second.shown != shown) {    // only this one goes back; the rest stay as they are
        std::size_t k = 0;
        for (std::size_t i = 0; i < g_put.size(); ++i) {
            Put const& p = g_put[i];
            if (real == reinterpret_cast<char const*>(p.real)) restore(p); else g_put[k++] = p;
        }
        g_put.resize(k);
    }
    if (old != g_names.end()) g_fakes.erase(old->second.shown);
    g_names[real] = {shown, id}; g_back_old = true;
    g_fakes.insert(shown);
    g_unknown.erase(real);
    return 0;
}
// self(name): your own real name
int SCENEHOOK_ALIGN_STACK __cdecl lua_self(lua_State* L) { std::string const n = text_arg(L, 1); Lock lock; if (good(n)) { put_back_brief(); g_self = n; } return 0; }
// (5) The real name back in the game's memory until the next frame is drawn, the way it is now: before that frame the names
// are changed again as always. For a command the game reads right now (an invite to someone whose shown name is longer).
// (7) frames: and left real in the game's own tables (not over heads) for that many frames more: the game reads some commands
// a little later (an invite read nothing while the name was only back until the next frame)
int SCENEHOOK_ALIGN_STACK __cdecl lua_release(lua_State* L) {
    std::string const real = text_arg(L, 1);
    int const frames = static_cast<int>(L_.tonumber(L, 2));
    if (!good(real)) return 0;
    Lock lock;
    if (frames > 0) g_pause[real] = frames > 600 ? 600 : frames;
    std::size_t k = 0;
    for (std::size_t i = 0; i < g_put.size(); ++i) {
        Put const& p = g_put[i];
        if (real == reinterpret_cast<char const*>(p.real)) restore(p); else g_put[k++] = p;
    }
    g_put.resize(k);
    return 0;
}
int SCENEHOOK_ALIGN_STACK __cdecl lua_clear(lua_State*) {
    Lock lock;
    put_back();
    g_names.clear(); g_fakes.clear(); g_unknown.clear(); g_back_old = true;     // (the places stay: what's there is checked every time)
    return 0;
}
// apply(): right now, not at the next frame (held names only)
int SCENEHOOK_ALIGN_STACK __cdecl lua_apply(lua_State*) {
    Lock lock;
    if (g_mode == Hold) { change_players(); change_fixed(); put_back_brief(); }
    return 0;
}
// mend() -> how many places still had a shown name and have the real one again
int SCENEHOOK_ALIGN_STACK __cdecl lua_mend(lua_State* L) {
    int n; { Lock lock; n = mend(); }
    L_.pushstring(L, std::to_string(n).c_str());
    return 1;
}
// unknown() -> names on screen without another name yet, one per line
int SCENEHOOK_ALIGN_STACK __cdecl lua_unknown(lua_State* L) {
    std::string s;
    { Lock lock; for (auto const& n : g_unknown) { s += n; s += '\n'; } g_unknown.clear(); }
    L_.pushstring(L, s.c_str());
    return 1;
}
// peek(index) -> the name at that place in the game's list (Anon checks with it that this is where names are)
int SCENEHOOK_ALIGN_STACK __cdecl lua_peek(lua_State* L) {
    DWORD const i = static_cast<DWORD>(L_.tonumber(L, 1));
    std::string s;
    {
        Lock lock;
        if (!g_array) g_array = find_array();
        if (g_array && i < 0x900) {
            std::uintptr_t const e = word(g_array + i * 4);
            if (e && can_read(e + kEntityIndex, 0x20)) s.assign(reinterpret_cast<char const*>(e + kEntityName), strnlen(reinterpret_cast<char const*>(e + kEntityName), kName));
        }
    }
    L_.pushstring(L, s.c_str());
    return 1;
}
int SCENEHOOK_ALIGN_STACK __cdecl lua_status(lua_State* L) {
    char s[420];
    { Lock lock; std::snprintf(s, sizeof(s), "%s, %lu frames, %lu changed in the last one, %u fixed places. Your name in the party list was written over %lu times%s%s", g_status, g_frames, g_changed, static_cast<unsigned>(g_places.size()), g_self_over, g_self_over ? ", last with " : "", g_self_last.c_str()); }
    L_.pushstring(L, s);
    return 1;
}

bool bind_lua() {
    static char const* const hosts[] = {"LuaCore.dll", "lua51.dll", "lua5.1.dll"};
    for (char const* host : hosts) {
        HMODULE const m = GetModuleHandleA(host);
        if (!m) continue;
#define BIND(f) L_.f = reinterpret_cast<decltype(L_.f)>(reinterpret_cast<void*>(GetProcAddress(m, "lua_" #f)))
        BIND(createtable); BIND(pushcclosure); BIND(setfield); BIND(pushstring); BIND(gettop); BIND(tonumber); BIND(tolstring);
#undef BIND
        if (L_.createtable && L_.pushcclosure && L_.setfield && L_.pushstring && L_.gettop && L_.tonumber && L_.tolstring) return true;
    }
    return false;
}
}

static int open_names(lua_State* L) {
    if (!bind_lua()) return 0;
    { Lock lock; put_back(); g_mode = Off; g_names.clear(); g_fakes.clear(); g_unknown.clear(); g_places.clear(); g_sweep_at = 0; g_back_old = true; g_self_over = 0; }
    L_.createtable(L, 0, 11);
    struct { char const* name; lua_CFunction f; } const all[] = {{"mode", lua_mode}, {"out", lua_out}, {"set", lua_set},
        {"clear", lua_clear}, {"apply", lua_apply}, {"mend", lua_mend}, {"unknown", lua_unknown}, {"peek", lua_peek}, {"status", lua_status}, {"self", lua_self}, {"release", lua_release}};
    for (auto const& q : all) { L_.pushcclosure(L, q.f, 0); L_.setfield(L, -2, q.name); }
    return 1;
}

// (a helper stays loaded until the game closes, so each new one needs a name of its own)
extern "C" __declspec(dllexport) int SCENEHOOK_ALIGN_STACK __cdecl luaopen__AnonNames9(lua_State* L) { return open_names(L); }

BOOL WINAPI DllMain(HINSTANCE, DWORD reason, LPVOID) {
    if (reason == DLL_PROCESS_ATTACH) InitializeCriticalSection(&g_lock);
    return TRUE;                                             // (once hooked it's pinned, so it never unloads before the game does)
}
