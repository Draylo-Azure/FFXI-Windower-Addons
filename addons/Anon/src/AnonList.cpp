// _AnonList6.dll - the linkshell members list and /search results with shown names, for the Anon addon.
// The game keeps an open list as a table: one entry every 0x4C bytes, four bytes that are the same in every entry, then the
// name (16 bytes, zero after it), then the character's id. A worker thread looks for that table (where it was last first,
// so a list that opens again is found at once) and writes the shown name over the real one; the real ones are kept and
// put back by restore(). Only names Anon gives it are changed. Part of Anon (Draylo), BSD 3-Clause.
// (6, Dec 27 2026) The game's memory is never read or written directly any more: the game frees and reuses memory on its own
// threads, and a block let go between "is it there?" and the read closed the game (crash in _AnonList5.dll at look_all).
// Every read and write now goes through ReadProcessMemory / WriteProcessMemory on this process, which fail instead of
// crashing, and the searches look through a copy, 64 KB at a time.
//   start()  focus("1"|"0")  set(real, shown)  clear()  found() -> the real names in the open list, one a line  restore() -> how many
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include "SceneHook.h"
#include <cstdint>
#include <cstring>
#include <cstdio>
#include <map>
#include <string>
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
    int(__cdecl* gettop)(lua_State*);
    char const*(__cdecl* tolstring)(lua_State*, int, std::size_t*);
} L_ {};
constexpr std::size_t kStride = 0x4C, kName = 16;
struct Put { std::uintptr_t at; char real[kName]; char shown[kName]; };
CRITICAL_SECTION g_lock;
std::map<std::string, std::string> g_names;          // real -> shown
std::vector<Put> g_put;                              // what is changed right now
std::vector<std::string> g_seen;                     // real names in the list found last
struct Area { std::uintptr_t base, end, last; };
std::vector<Area> g_areas;                           // where lists turned up before: looked through often, since the game puts a new
                                                     // list somewhere else each time, but mostly in the same area
std::vector<std::uintptr_t> g_hist;                  // the exact places lists were at before (the game reuses some)
std::size_t g_slice = 0;                             // how far each frame's look through the areas has got
SceneBus* g_bus = nullptr; scenehook_stub_fn g_next = nullptr; bool g_hooked = false;
volatile LONG g_frames = 0, g_frame_finds = 0;
std::vector<std::uintptr_t> g_tables;                // the first entry's name of each list found (a few things look like one: all are kept)
constexpr std::uint32_t g_mark = 0x00C161FF;       // the four bytes before every name in the members list, as seen (only for a list of one)
volatile LONG g_on = 0, g_focus = 1; HANDLE g_thread = nullptr;
volatile LONG g_quick_ms = 0, g_scans = 0, g_scan_ms = 0, g_regions = 0, g_found = 0, g_writes = 0;

bool page_ok(std::uintptr_t a, std::size_t n, bool write) {
    MEMORY_BASIC_INFORMATION mbi;
    if (!a || VirtualQuery(reinterpret_cast<void*>(a), &mbi, sizeof(mbi)) != sizeof(mbi)) return false;
    if (mbi.State != MEM_COMMIT || (mbi.Protect & (PAGE_GUARD | PAGE_NOACCESS))) return false;
    DWORD const p = mbi.Protect & 0xFF;
    if (p != PAGE_READWRITE && p != PAGE_EXECUTE_READWRITE && (write || p != PAGE_READONLY)) return false;
    return a + n <= reinterpret_cast<std::uintptr_t>(mbi.BaseAddress) + mbi.RegionSize;
}
bool good_name(char const* s) {                      // A-Z, then 2-14 a-z, then zeros to the end of the 16 bytes
    if (s[0] < 'A' || s[0] > 'Z') return false;
    int n = 1;
    while (n < 15 && s[n] >= 'a' && s[n] <= 'z') ++n;
    if (n < 3) return false;
    for (std::size_t i = static_cast<std::size_t>(n); i < kName; ++i) if (s[i]) return false;
    return true;
}
// safe copies: false (and nothing changed) where the memory isn't there (any more)
bool rd(std::uintptr_t a, void* out, std::size_t n) {
    SIZE_T got = 0;
    return a && ReadProcessMemory(GetCurrentProcess(), reinterpret_cast<LPCVOID>(a), out, n, &got) && got == n;
}
bool wr(std::uintptr_t a, void const* in, std::size_t n) {
    SIZE_T got = 0;
    return a && WriteProcessMemory(GetCurrentProcess(), reinterpret_cast<LPVOID>(a), in, n, &got) && got == n;
}
std::uint32_t u32(std::uintptr_t a) { std::uint32_t v = 0; if (!rd(a, &v, 4)) return 0; return v; }
std::uint32_t u32b(unsigned char const* b) { std::uint32_t v; std::memcpy(&v, b, 4); return v; }
// is there a table whose first name is at 'at'? -> how many entries (0: none). Reads nothing at or past 'end'.
int entries(std::uintptr_t at, std::uintptr_t end, std::uint32_t* seen_mark) {
    int n = 0;
    std::uint32_t mark = 0;
    for (std::uintptr_t p = at; p + kName + 8 <= end && n < 200; p += kStride) {
        unsigned char e[4 + kName + 8];              // the mark, the name and the id, copied
        if (!rd(p - 4, e, sizeof(e))) break;
        if (!good_name(reinterpret_cast<char const*>(e + 4))) break;
        std::uint32_t const m = u32b(e), id = u32b(e + 4 + 20);
        if (id == 0 || id >= 0x1000000) break;
        if (n == 0) mark = m; else if (m != mark) break;
        ++n;
    }
    if (n == 1 && mark != g_mark) return 0;          // one entry alone: only with the known mark
    if (seen_mark) *seen_mark = mark;
    return n;
}
bool region(std::uintptr_t a, std::uintptr_t* base, std::uintptr_t* end) {
    MEMORY_BASIC_INFORMATION mbi;
    if (!a || VirtualQuery(reinterpret_cast<void*>(a), &mbi, sizeof(mbi)) != sizeof(mbi) || mbi.State != MEM_COMMIT) return false;
    *base = reinterpret_cast<std::uintptr_t>(mbi.BaseAddress); *end = *base + mbi.RegionSize;
    return true;
}
int table_at(std::uintptr_t at) {                    // a table whose first entry is here (and not one entry further in)
    std::uintptr_t base = 0, end = 0;
    if (!region(at, &base, &end) || at < base + 4 || !page_ok(base, 4, true)) return 0;
    std::uint32_t mark = 0;
    int const n = entries(at, end, &mark);
    if (!n) return 0;
    if (at >= base + kStride + 4 && entries(at - kStride, end, nullptr)) return 0;
    (void)mark;
    return n;
}
bool still(Put const& p) {
    char now[kName];
    return page_ok(p.at, kName, true) && rd(p.at, now, kName) && std::memcmp(now, p.shown, kName) == 0;
}
void put_back() {
    for (Put const& p : g_put) if (still(p)) wr(p.at, p.real, kName);
    g_put.clear();
}
// the table at 'at' with n entries: note its names, and change those Anon has a shown name for
void change(std::uintptr_t at, int n, std::vector<std::string>& seen) {
    for (int i = 0; i < n; ++i) {
        std::uintptr_t const p = at + static_cast<std::uintptr_t>(i) * kStride;
        if (!page_ok(p, kName, true)) break;
        Put const* mine = nullptr;
        for (Put const& q : g_put) if (q.at == p && still(q)) mine = &q;
        char here[kName + 1] {};
        if (!mine && !rd(p, here, kName)) break;
        std::string const real = mine ? std::string(mine->real, strnlen(mine->real, kName)) : std::string(here);
        seen.push_back(real);
        auto const it = g_names.find(real);
        if (mine) {
            if (it == g_names.end() || it->second != mine->shown) {        // not to be shown any more, or as another name now
                wr(p, mine->real, kName);
                for (std::size_t k = 0; k < g_put.size(); ++k) if (g_put[k].at == p) { g_put.erase(g_put.begin() + static_cast<long>(k)); break; }
            } else continue;
        }
        if (it == g_names.end() || it->second.empty() || it->second.size() >= kName) continue;
        Put q {}; q.at = p;
        if (!rd(p, q.real, kName)) break;
        std::memcpy(q.shown, it->second.data(), it->second.size());
        if (!wr(p, q.shown, kName)) break;
        g_put.push_back(q);
        InterlockedExchange(&g_writes, g_writes + 1);
    }
}
bool quick(char const* s) {                       // a cheap first look (in a copy): two small letters after the capital, an id 20 bytes on
    if (s[1] < 'a' || s[1] > 'z' || s[2] < 'a' || s[2] > 'z') return false;
    std::uint32_t const id = u32b(reinterpret_cast<unsigned char const*>(s + 20));
    return id && id < 0x1000000 && !s[15];
}
// every place from lo up to hi (4 apart) that starts like a name, looked at in a copy 64 KB at a time: f(q) -> where to go on
// (q + 4 as a rule), or 0 to stop. A piece that can't be copied (let go meanwhile) is passed over; the next search sees it again
template <class F> void scan_copy(std::uintptr_t lo, std::uintptr_t hi, F f) {
    constexpr std::size_t kChunk = 0x10000, kTail = kName + 24;
    std::vector<unsigned char> buf(kChunk + kTail);
    std::uintptr_t cs = 0, ce = 0;                   // the copy holds cs .. ce
    for (std::uintptr_t q = lo; q + kTail < hi;) {
        if (q < cs || q + kTail > ce) {
            std::size_t const n = hi - q < kChunk + kTail ? static_cast<std::size_t>(hi - q) : kChunk + kTail;
            std::size_t m = n;
            if (!rd(q, buf.data(), m)) {             // part of it is gone: as far as this page goes (and a little into the next)
                std::size_t const to_page = static_cast<std::size_t>(0x1000 - (q & 0xFFF));
                m = n < to_page + kTail ? n : to_page + kTail;
                if (!rd(q, buf.data(), m)) {
                    m = n < to_page ? n : to_page;
                    if (m <= kTail || !rd(q, buf.data(), m)) { cs = ce = 0; q = (q + to_page) | (q & 3); continue; }   // past this page
                }
            }
            cs = q; ce = q + m;
        }
        char const* s = reinterpret_cast<char const*>(buf.data() + (q - cs));
        if (s[0] < 'A' || s[0] > 'Z' || !quick(s)) { q += 4; continue; }
        std::uintptr_t const next = f(q);
        if (!next) return;
        q = next > q ? next : q + 4;
    }
}
std::uintptr_t look_near(std::uintptr_t around) {    // 256 KB either side of where it was last
    MEMORY_BASIC_INFORMATION mbi;
    if (!around || VirtualQuery(reinterpret_cast<void*>(around), &mbi, sizeof(mbi)) != sizeof(mbi) || mbi.State != MEM_COMMIT) return 0;
    std::uintptr_t const base = reinterpret_cast<std::uintptr_t>(mbi.BaseAddress), end = base + mbi.RegionSize;
    if (!page_ok(base, 4, true)) return 0;
    std::uintptr_t const lo = around > base + 0x40004 ? (around - 0x40000) & ~std::uintptr_t(3) : base + 4;
    std::uintptr_t const hi = end - around > 0x40000 ? around + 0x40000 : end;
    std::uintptr_t best = 0;                         // the closest one that isn't a list we know already
    scan_copy(lo, hi, [&](std::uintptr_t p) -> std::uintptr_t {
        if (!entries(p, end, nullptr) || !table_at(p)) return p + 4;
        bool known = false;
        for (std::uintptr_t t : g_tables) known = known || t == p;
        std::uintptr_t const d = p > around ? p - around : around - p;
        if (!known && (!best || d < (best > around ? best - around : around - best))) best = p;
        return p + 4;
    });
    return best;
}
std::vector<std::uintptr_t> look_all() {           // every table there is now (at most 16)
    std::vector<std::uintptr_t> got;
    MEMORY_BASIC_INFORMATION mbi;
    InterlockedExchange(&g_regions, 0);
    for (std::uintptr_t a = 0x10000; a < 0x7FFF0000 && g_on && got.size() < 16;) {
        if (VirtualQuery(reinterpret_cast<void*>(a), &mbi, sizeof(mbi)) != sizeof(mbi) || mbi.RegionSize == 0) break;
        std::uintptr_t const base = reinterpret_cast<std::uintptr_t>(mbi.BaseAddress), end = base + mbi.RegionSize;
        DWORD const p = mbi.Protect & 0xFF;
        if (mbi.State == MEM_COMMIT && !(mbi.Protect & PAGE_GUARD) && (p == PAGE_READWRITE || p == PAGE_EXECUTE_READWRITE || p == PAGE_WRITECOPY) && mbi.RegionSize < 0x10000000) {
            InterlockedExchange(&g_regions, g_regions + 1);
            scan_copy(base + 4, end, [&](std::uintptr_t q) -> std::uintptr_t {
                if (got.size() >= 16 || !g_on) return 0;
                int const n = entries(q, end, nullptr);
                if (n >= 1 && (q - base < kStride + 4 || !entries(q - kStride, end, nullptr))) { got.push_back(q); return q + static_cast<std::uintptr_t>(n) * kStride; }
                return q + 4;
            });
            Sleep(0);
        }
        a = end;
    }
    return got;
}
// new tables between lo and hi (inside the area base..end) join the others -> how many were new
int scan_range(std::uintptr_t lo, std::uintptr_t hi, std::uintptr_t base, std::uintptr_t end) {
    int added = 0;
    lo = (lo < base + 4 ? base + 4 : lo) & ~std::uintptr_t(3);
    if (hi > end) hi = end;
    scan_copy(lo, hi, [&](std::uintptr_t q) -> std::uintptr_t {
        if (g_tables.size() >= 16) return 0;
        int const n = entries(q, end, nullptr);
        if (!n || (q >= base + kStride + 4 && entries(q - kStride, end, nullptr))) return q + 4;
        bool have = false;
        for (std::uintptr_t t : g_tables) have = have || t == q;
        if (!have) { g_tables.push_back(q); InterlockedExchange(&g_found, g_found + 1); ++added; }
        return q + static_cast<std::uintptr_t>(n) * kStride;
    });
    return added;
}
// the part of an area that's looked through: 8 MB round the last list at most
void area_span(Area const& a, std::uintptr_t* lo, std::uintptr_t* hi) {
    *lo = a.base + 4; *hi = a.end;
    if (*hi - *lo > 0x800000) { *lo = a.last > a.base + 0x400004 ? a.last - 0x400000 : a.base + 4; *hi = a.end - *lo > 0x800000 ? *lo + 0x800000 : a.end; }
}
// look through the areas where lists were before (8 MB round the last one at most): new tables there join the others
void look_areas() {
    for (Area const& a : g_areas) {
        std::uintptr_t base = 0, end = 0, lo = 0, hi = 0;
        if (!region(a.last, &base, &end) || base != a.base || !page_ok(base, 4, true)) continue;
        area_span(a, &lo, &hi);
        scan_range(lo, hi, base, end);
    }
}
void note_area(std::uintptr_t t) {                   // a list with names Anon wrote: remember its area
    std::uintptr_t base = 0, end = 0;
    if (!region(t, &base, &end)) return;
    bool known = false;
    for (std::uintptr_t h : g_hist) known = known || h == t;
    if (!known) { if (g_hist.size() >= 32) g_hist.erase(g_hist.begin()); g_hist.push_back(t); }
    for (Area& a : g_areas) if (a.base == base) { a.last = t; a.end = end; return; }
    if (g_areas.size() >= 4) g_areas.erase(g_areas.begin());
    g_areas.push_back({base, end, t});
}
// every list found is looked at again every 0.1 second (cheap); one that's gone is looked for close by; all of memory is
// searched every 4 seconds or so, and only in the window you're using
void refresh() {
    std::vector<std::string> seen;
    std::vector<std::uintptr_t> keep;
    for (std::uintptr_t t : g_tables) {
        int n = table_at(t);
        if (!n) { std::uintptr_t const near_ = look_near(t); if (near_) { t = near_; n = table_at(t); } }
        bool dup = false;
        for (std::uintptr_t k : keep) dup = dup || k == t;
        if (n && !dup) {
            std::size_t const before = g_put.size();
            change(t, n, seen); keep.push_back(t);
            bool ours = g_put.size() > before;
            for (Put const& q : g_put) ours = ours || (q.at >= t && q.at < t + static_cast<std::uintptr_t>(n) * kStride);
            if (ours) note_area(t);
        }
    }
    g_tables.swap(keep);
    g_seen.swap(seen);
}
DWORD WINAPI worker(LPVOID) {
    int round = 0;
    while (true) {
        Sleep(100);
        if (!g_on) continue;
        EnterCriticalSection(&g_lock);
        if (round % 3 == 0 && g_focus && !g_areas.empty()) {
            DWORD const q0 = GetTickCount();
            look_areas();
            InterlockedExchange(&g_quick_ms, static_cast<LONG>(GetTickCount() - q0));
        }
        refresh();
        LeaveCriticalSection(&g_lock);
        if (++round % 40 || !g_focus) continue;
        DWORD const t0 = GetTickCount();
        std::vector<std::uintptr_t> const found = look_all();
        InterlockedExchange(&g_scans, g_scans + 1); InterlockedExchange(&g_scan_ms, static_cast<LONG>(GetTickCount() - t0));
        EnterCriticalSection(&g_lock);
        for (std::uintptr_t f : found) {
            bool have = false;
            for (std::uintptr_t t : g_tables) have = have || t == f;
            if (!have && g_tables.size() < 16) { g_tables.push_back(f); InterlockedExchange(&g_found, g_found + 1); }
        }
        if (g_on) refresh();
        LeaveCriticalSection(&g_lock);
    }
}
// Just before the game draws each frame (the window you're using): the places lists were before, and a slice of 1 MB of the
// areas, so a list that has just come is changed before it's ever drawn. Never waits: if the worker is busy, next frame.
void frame_check() {
    if (!g_on || !g_focus || (g_areas.empty() && g_hist.empty())) return;
    if (!TryEnterCriticalSection(&g_lock)) return;
    std::size_t const before = g_tables.size();
    for (std::uintptr_t h : g_hist) {
        bool have = false;
        for (std::uintptr_t t : g_tables) have = have || t == h;
        if (!have && g_tables.size() < 16 && table_at(h)) g_tables.push_back(h);
    }
    std::size_t total = 0;                           // one slice of 1 MB a frame, going round all the areas
    for (Area const& a : g_areas) { std::uintptr_t lo, hi; area_span(a, &lo, &hi); total += hi - lo; }
    if (total) {
        std::size_t at = g_slice % total;
        for (Area const& a : g_areas) {
            std::uintptr_t lo, hi; area_span(a, &lo, &hi);
            std::size_t const len = hi - lo;
            if (at >= len) { at -= len; continue; }
            std::uintptr_t base = 0, end = 0;
            if (region(a.last, &base, &end) && base == a.base && page_ok(base, 4, true))
                scan_range(lo + at, lo + at + 0x100000 + 0x400 < hi ? lo + at + 0x100000 + 0x400 : hi, base, end);
            break;
        }
        g_slice = (g_slice % total) + 0x100000;
    }
    if (g_tables.size() > before) InterlockedExchange(&g_frame_finds, g_frame_finds + 1);
    refresh();
    LeaveCriticalSection(&g_lock);
    InterlockedExchange(&g_frames, g_frames + 1);
}
void SCENEHOOK_ALIGN_STACK __fastcall front(void* renderer, void* unused) {
    frame_check();
    g_next(renderer, unused);
}
void hook_frames() {                                 // in front of SceneHook's trampoline, as the name helper does; for good (pinned)
    if (g_hooked) return;
    g_bus = scenehook_attach();
    if (!g_bus || !scenehook_ensure_hook(g_bus)) return;
    g_next = g_bus->trampoline;
    MemoryBarrier();
    g_bus->trampoline = &front;
    InterlockedCompareExchangePointer(reinterpret_cast<void* volatile*>(g_bus->owner_ptr), reinterpret_cast<void*>(&front), reinterpret_cast<void*>(g_next));
    g_hooked = true;
}
char const* text(lua_State* L, int i) { char const* s = L_.gettop(L) >= i ? L_.tolstring(L, i, nullptr) : nullptr; return s ? s : ""; }
int ALIGN __cdecl lua_start(lua_State*) {
    if (!g_thread) {
        HMODULE self = nullptr;                          // kept loaded for good: the thread must never outlive its code
        GetModuleHandleExA(GET_MODULE_HANDLE_EX_FLAG_PIN | GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS, reinterpret_cast<LPCSTR>(&lua_start), &self);
        g_thread = CreateThread(nullptr, 0, worker, nullptr, 0, nullptr);
    }
    hook_frames();
    InterlockedExchange(&g_on, 1);
    return 0;
}
int ALIGN __cdecl lua_set(lua_State* L) {
    std::string const r = text(L, 1), s = text(L, 2);
    if (r.size() < 3 || r.size() >= kName || s.size() < 3 || s.size() >= kName) return 0;
    EnterCriticalSection(&g_lock); g_names[r] = s; LeaveCriticalSection(&g_lock);
    return 0;
}
int ALIGN __cdecl lua_focus(lua_State* L) { InterlockedExchange(&g_focus, std::strcmp(text(L, 1), "1") == 0 ? 1 : 0); return 0; }
int ALIGN __cdecl lua_status(lua_State* L) {     // for //anon check
    std::string out;
    char b[200];
    EnterCriticalSection(&g_lock);
    std::snprintf(b, sizeof(b), "on %ld, focus %ld, full searches %ld (last %ld ms, %ld areas), quick look %ld ms in %u, each frame: %s, %ld found there, lists %u, %u shown now, names written %ld, names known %u",
        static_cast<long>(g_on), static_cast<long>(g_focus), static_cast<long>(g_scans), static_cast<long>(g_scan_ms), static_cast<long>(g_regions),
        static_cast<long>(g_quick_ms), static_cast<unsigned>(g_areas.size()), g_hooked ? "on" : "no hook", static_cast<long>(g_frame_finds), static_cast<unsigned>(g_tables.size()), static_cast<unsigned>(g_put.size()), static_cast<long>(g_writes), static_cast<unsigned>(g_names.size()));
    out = b;
    for (std::uintptr_t t : g_tables) {
        int const n = table_at(t);
        char first[kName + 1] {};
        if (n && !rd(t, first, kName)) first[0] = 0;
        std::snprintf(b, sizeof(b), "; 0x%08lX: %d, mark %08lX, %s", static_cast<unsigned long>(t), n, n ? static_cast<unsigned long>(u32(t - 4)) : 0ul, first);
        out += b;
    }
    LeaveCriticalSection(&g_lock);
    L_.pushstring(L, out.c_str()); return 1;
}
int ALIGN __cdecl lua_clear(lua_State*) { EnterCriticalSection(&g_lock); g_names.clear(); LeaveCriticalSection(&g_lock); return 0; }
int ALIGN __cdecl lua_found(lua_State* L) {
    std::string s;
    EnterCriticalSection(&g_lock); for (std::string const& n : g_seen) { s += n; s += '\n'; } LeaveCriticalSection(&g_lock);
    L_.pushstring(L, s.c_str()); return 1;
}
int ALIGN __cdecl lua_restore(lua_State* L) {
    InterlockedExchange(&g_on, 0);
    EnterCriticalSection(&g_lock);
    std::size_t const n = g_put.size();
    put_back(); g_seen.clear(); g_tables.clear();
    LeaveCriticalSection(&g_lock);
    L_.pushstring(L, std::to_string(n).c_str()); return 1;
}
}
extern "C" __declspec(dllexport) int ALIGN __cdecl luaopen__AnonList6(lua_State* L) {
    static bool ready = false;
    if (!ready) { InitializeCriticalSection(&g_lock); ready = true; }
    for (char const* host : {"LuaCore.dll", "lua51.dll", "lua5.1.dll"}) {
        HMODULE const m = GetModuleHandleA(host);
        if (!m) continue;
#define BIND(f) L_.f = reinterpret_cast<decltype(L_.f)>(reinterpret_cast<void*>(GetProcAddress(m, "lua_" #f)))
        BIND(createtable); BIND(pushcclosure); BIND(setfield); BIND(pushstring); BIND(gettop); BIND(tolstring);
#undef BIND
        if (!L_.createtable || !L_.pushcclosure || !L_.setfield || !L_.pushstring || !L_.gettop || !L_.tolstring) continue;
        L_.createtable(L, 0, 7);
        L_.pushcclosure(L, lua_status, 0); L_.setfield(L, -2, "status");
        L_.pushcclosure(L, lua_focus, 0); L_.setfield(L, -2, "focus");
        L_.pushcclosure(L, lua_start, 0); L_.setfield(L, -2, "start");
        L_.pushcclosure(L, lua_set, 0); L_.setfield(L, -2, "set");
        L_.pushcclosure(L, lua_clear, 0); L_.setfield(L, -2, "clear");
        L_.pushcclosure(L, lua_found, 0); L_.setfield(L, -2, "found");
        L_.pushcclosure(L, lua_restore, 0); L_.setfield(L, -2, "restore");
        return 1;
    }
    return 0;
}
BOOL WINAPI DllMain(HINSTANCE, DWORD, LPVOID) { return TRUE; }
