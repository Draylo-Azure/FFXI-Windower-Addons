// easel.cpp - draws the texts and pictures of Draylo's Windower addons on the graphics card, all of them in one go.
// Copyright (c) 2026, Draylo. The hook in the game's frame is UiHook.h from jintawk's nui (BSD 3-Clause); pictures are read by
// stb_image (public domain).
//
// Windower gives every text a little picture of its own, draws it again with GDI+ at every change, and draws each one apart.
// This keeps every letter once, on a few shared sheets, and draws all addons' texts and pictures from lists that only change
// when something changed. It answers the same functions (windower.text.*, windower.prim.*) with the same sizes and places, so
// an addon doesn't know the difference. easel.lua puts it in place, for the addons on its list.
//
// One copy serves every addon in a game window and stays loaded until the game closes. Each addon has a "context": its own
// texts and pictures, and a place in the order. Within one, pictures lie under texts, and older ones under newer ones.
#include <windows.h>
#include <d3d8.h>
#include <gdiplus.h>

#include "FrontHook.h"
#include "UiHook.h"
#include "luaapi.hpp"
#define STB_IMAGE_IMPLEMENTATION
#define STB_IMAGE_STATIC
#define STBI_WINDOWS_UTF8
#define STBI_NO_HDR
#define STBI_NO_PIC
#define STBI_NO_PNM
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-function"
#include "stb_image.h"
#pragma GCC diagnostic pop

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <deque>
#include <map>
#include <memory>
#include <string>
#include <unordered_map>
#include <vector>

namespace {
using nui::lua;
using nui::lua_CFunction;
char const* const kVersion = "1.1.0";

CRITICAL_SECTION g_cs;
struct Guard { Guard() { EnterCriticalSection(&g_cs); } ~Guard() { LeaveCriticalSection(&g_cs); } };
unsigned long g_frame = 0;
float g_scale = 1.0f;                                    // the screen's pixels for one of Windower's
float g_ui_w = 0, g_ui_h = 0;
LARGE_INTEGER g_qf;
double us() { LARGE_INTEGER t; QueryPerformanceCounter(&t); return double(t.QuadPart) * 1e6 / double(g_qf.QuadPart); }

struct Vtx { float x, y, z, rhw; DWORD c; float u, v; };
struct Tex;
struct Batch { Tex* tex; int page; bool linear, wrap; unsigned first, count; };

std::wstring wide(char const* s, std::size_t n) {        // UTF-8; anything else is read letter by letter
    if (!n) return {};
    int k = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, s, int(n), nullptr, 0);
    UINT cp = CP_UTF8; DWORD fl = MB_ERR_INVALID_CHARS;
    if (k <= 0) { cp = 1252; fl = 0; k = MultiByteToWideChar(cp, fl, s, int(n), nullptr, 0); }
    std::wstring o(std::size_t(std::max(k, 0)), L'\0');
    if (k > 0) MultiByteToWideChar(cp, fl, s, int(n), &o[0], k);
    return o;
}

// ------------------------------------------------------------------------------------------------ pictures
struct Tex {
    std::wstring path;
    unsigned long long stamp = 0;                        // the file's time and size: a file written again is another picture
    LONG refs = 0;
    int state = 0;                                       // 0 waiting to be read, 1 being read, 2 read, 3 on the card, 4 can't be read
    int w = 0, h = 0;
    std::vector<DWORD> px;
    IDirect3DTexture8* t = nullptr;
    unsigned long used = 0;
    DWORD tick = 0;
};
std::map<std::pair<std::wstring, unsigned long long>, std::unique_ptr<Tex>> g_tex;
std::deque<Tex*> g_todo;
HANDLE g_wake = nullptr;
int g_threads = 0;
long g_tex_bytes = 0;

void read_one(Tex* t) {                                  // (not locked; nobody frees a picture that is being read)
    std::vector<unsigned char> d;
    HANDLE f = CreateFileW(t->path.c_str(), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, nullptr, OPEN_EXISTING, 0, nullptr);
    if (f != INVALID_HANDLE_VALUE) {
        DWORD const n = GetFileSize(f, nullptr);
        DWORD got = 0;
        if (n != INVALID_FILE_SIZE && n > 0 && n < (64u << 20)) { d.resize(n); if (!ReadFile(f, d.data(), n, &got, nullptr) || got != n) d.clear(); }
        CloseHandle(f);
    }
    int w = 0, h = 0, c = 0;
    unsigned char* p = nullptr;
    if (!d.empty() && stbi_info_from_memory(d.data(), int(d.size()), &w, &h, &c) && w > 0 && h > 0 && w <= 8192 && h <= 8192)
        p = stbi_load_from_memory(d.data(), int(d.size()), &w, &h, &c, 4);
    std::vector<DWORD> px;
    if (p) {
        px.resize(std::size_t(w) * h);
        for (std::size_t i = 0; i < px.size(); ++i) px[i] = DWORD(p[i * 4 + 3]) << 24 | DWORD(p[i * 4]) << 16 | DWORD(p[i * 4 + 1]) << 8 | p[i * 4 + 2];
        stbi_image_free(p);
    }
    Guard g;
    if (px.empty()) { t->state = 4; return; }
    t->px.swap(px); t->w = w; t->h = h; t->state = 2;
}
DWORD WINAPI reader(void*) {
    for (;;) {
        Tex* t = nullptr;
        { Guard g; if (!g_todo.empty()) { t = g_todo.front(); g_todo.pop_front(); t->state = 1; } }
        if (!t) { WaitForSingleObject(g_wake, INFINITE); continue; }
        try { read_one(t); } catch (...) { Guard g; t->px.clear(); t->state = 4; }
        SetEvent(g_wake);                                // (there may be more for the other one)
    }
}
Tex* tex_get(std::string const& path) {                  // (locked)
    std::wstring w = wide(path.data(), path.size());
    for (wchar_t& c : w) if (c == L'/') c = L'\\';
    WIN32_FILE_ATTRIBUTE_DATA a {};
    unsigned long long stamp = 0;
    // a file that was there a moment ago isn't looked at again: moving pictures change dozens of times a frame
    static std::unordered_map<std::wstring, std::pair<unsigned long long, DWORD>> seen;
    DWORD const now = GetTickCount();
    auto const it = seen.find(w);
    if (it != seen.end() && now - it->second.second < 1000) stamp = it->second.first;
    else if (GetFileAttributesExW(w.c_str(), GetFileExInfoStandard, &a))
        stamp = ((unsigned long long)a.ftLastWriteTime.dwHighDateTime << 32 | a.ftLastWriteTime.dwLowDateTime) * 31 + a.nFileSizeLow;
    if (stamp && (it == seen.end() || now - it->second.second >= 1000)) { if (seen.size() > 20000) seen.clear(); seen[w] = {stamp, now}; }
    auto& slot = g_tex[{w, stamp}];
    if (!slot) {
        slot.reset(new Tex);
        slot->path = w; slot->stamp = stamp;
        if (!stamp) slot->state = 4;
        else { g_todo.push_back(slot.get()); if (g_threads < 2) { ++g_threads; if (HANDLE h = CreateThread(nullptr, 0, reader, nullptr, 0, nullptr)) CloseHandle(h); } SetEvent(g_wake); }
    }
    ++slot->refs;
    slot->tick = GetTickCount();
    return slot.get();
}
void tex_drop(Tex* t) { if (t) { --t->refs; t->tick = GetTickCount(); } }

// ------------------------------------------------------------------------------------------------ letters
constexpr int kPage = 1024;
struct Page {
    std::vector<unsigned char> a;                        // how much of each pixel a letter covers
    IDirect3DTexture8* t = nullptr;
    int x = 0, y = 0, row = 0;                           // where the next letter goes
    int x0 = kPage, y0 = kPage, x1 = 0, y1 = 0;          // changed since it was last sent
};
std::vector<std::unique_ptr<Page>> g_page;
unsigned g_sheets = 1;                                   // goes up when the sheets are wiped: every text lays out again
struct Cell { short page, x, y, w, h, ox, oy; };         // page -1: nothing to draw
struct Font {
    std::wstring name; float em; int style;
    float line = 0, bx = 0, by = 0;                      // a line's height; where GDI+ begins to write
    std::unordered_map<wchar_t, float> adv;
    std::unordered_map<unsigned long long, Cell> cell;   // letter, eighth of a pixel, half stroke width
    std::unique_ptr<Gdiplus::FontFamily> fam;
    std::unique_ptr<Gdiplus::Font> font, big;
};
std::map<std::wstring, std::unique_ptr<Font>> g_font;
ULONG_PTR g_gdip = 0;
std::unique_ptr<Gdiplus::Bitmap> g_ruler;
std::unique_ptr<Gdiplus::Graphics> g_rg;

Gdiplus::StringFormat& format() {
    static Gdiplus::StringFormat f(0xC04);               // (Windower's: no font fallback, spaces at the end count)
    return f;
}
constexpr float kBig = 256;                              // widths are measured this big and scaled down: small ones would be rounded
Gdiplus::RectF measure(Font& f, wchar_t c) {
    Gdiplus::CharacterRange r(0, 1);
    Gdiplus::StringFormat s(0xC04);
    s.SetMeasurableCharacterRanges(1, &r);
    Gdiplus::Region reg;
    Gdiplus::RectF b(0, 0, 0, 0);
    if (g_rg->MeasureCharacterRanges(&c, 1, f.big.get(), Gdiplus::RectF(0, 0, 100000, 100000), &s, 1, &reg) == Gdiplus::Ok) reg.GetBounds(&b, g_rg.get());
    float const k = f.em / kBig;
    return Gdiplus::RectF(b.X * k, b.Y * k, b.Width * k, b.Height * k);
}
bool has_family(std::wstring const& n) { Gdiplus::FontFamily f(n.c_str()); return f.IsAvailable(); }
Font* font_get(std::wstring const& name, float em, int style) {      // em: in Windower's pixels
    wchar_t k[32];
    std::swprintf(k, 32, L"|%.3f|%d", double(em), style);
    auto& slot = g_font[name + k];
    if (slot) return slot->font ? slot.get() : nullptr;
    slot.reset(new Font);
    Font& f = *slot;
    f.name = name; f.em = em; f.style = style;
    f.fam.reset(new Gdiplus::FontFamily(name.c_str()));
    if (!f.fam->IsAvailable()) f.fam.reset(Gdiplus::FontFamily::GenericSansSerif()->Clone());
    if (!f.fam->IsStyleAvailable(style)) {               // (some fonts have no upright or no bold kind)
        for (int s : {style & ~1, style & ~2, 0, 1, 2, 3}) if (f.fam->IsStyleAvailable(s)) { f.style = s; break; }
    }
    f.font.reset(new Gdiplus::Font(f.fam.get(), std::max(em, 0.5f), f.style, Gdiplus::UnitPixel));
    if (f.font->GetLastStatus() != Gdiplus::Ok) { f.font.reset(); return nullptr; }
    f.big.reset(new Gdiplus::Font(f.fam.get(), kBig, f.style, Gdiplus::UnitPixel));
    f.line = std::ceil(f.font->GetHeight(g_rg.get()));
    Gdiplus::RectF const b = measure(f, L' ');
    f.bx = b.X; f.by = b.Y;
    return &f;
}
float advance(Font& f, wchar_t c) {
    auto it = f.adv.find(c);
    if (it != f.adv.end()) return it->second;
    float const w = c < 32 ? 0.0f : measure(f, c).Width;
    f.adv[c] = w;
    return w;
}
void sheets_wipe() {
    for (auto& p : g_page) { std::fill(p->a.begin(), p->a.end(), 0); p->x = p->y = p->row = 0; p->x0 = p->y0 = 0; p->x1 = p->y1 = kPage; }
    for (auto& f : g_font) f.second->cell.clear();
    ++g_sheets;
}
bool g_full = false;
bool sheet_room(int w, int h, int& page, int& x, int& y) {
    if (w > kPage || h > kPage - 8) return false;
    for (page = 0;; ++page) {
        if (page == int(g_page.size())) {
            if (page >= 10) { g_full = true; return false; }
            g_page.emplace_back(new Page);
            Page& p = *g_page.back();
            p.a.assign(std::size_t(kPage) * kPage, 0);
        }
        Page& p = *g_page[std::size_t(page)];
        if (!p.y && !p.x && !p.row) {                    // the first corner is solid: boxes are drawn from the same sheet
            for (int j = 0; j < 8; ++j) for (int i = 0; i < 8; ++i) p.a[std::size_t(j) * kPage + i] = 255;
            p.x = 10; p.row = 10; p.x0 = p.y0 = 0; p.x1 = std::max(p.x1, 8); p.y1 = std::max(p.y1, 8);
        }
        if (p.x + w > kPage) { p.x = 0; p.y += p.row; p.row = 0; }
        if (p.y + h > kPage) { p.x = kPage; continue; }
        x = p.x; y = p.y;
        p.x += w; p.row = std::max(p.row, h);
        return true;
    }
}
// a letter as Windower draws it, its path filled (or its outline, `stroke` wide on each side), `phase` eighths of a pixel to the right
Cell const& cell_get(Font& f, wchar_t c, int phase, float stroke) {
    int const hs = int(stroke * g_scale * 4 + 0.5f);
    unsigned long long const k = (unsigned long long)c | (unsigned long long)phase << 16 | (unsigned long long)hs << 20;
    auto it = f.cell.find(k);
    if (it != f.cell.end()) return it->second;
    Cell& q = f.cell[k];
    q = Cell {-1, 0, 0, 0, 0, 0, 0};
    float const em = f.em * g_scale, s = stroke * g_scale;
    Gdiplus::GraphicsPath path;
    path.AddString(&c, 1, f.fam.get(), f.style, em, Gdiplus::PointF(-f.bx * g_scale + float(phase) / 8, -f.by * g_scale), &format());
    Gdiplus::RectF b;
    if (path.GetLastStatus() != Gdiplus::Ok || path.GetPointCount() <= 0) return q;
    path.GetBounds(&b);
    if (b.Width <= 0 && b.Height <= 0) return q;
    int const m = int(std::ceil(s)) + 1;
    int const x0 = int(std::floor(b.X)) - m, y0 = int(std::floor(b.Y)) - m;
    int const w = int(std::ceil(b.X + b.Width)) + m - x0, h = int(std::ceil(b.Y + b.Height)) + m - y0;
    if (w <= 0 || h <= 0 || w > 900 || h > 900) return q;
    int page = 0, x = 0, y = 0;
    if (!sheet_room(w + 1, h + 1, page, x, y)) { if (g_full) f.cell.erase(k); static Cell none; none = Cell {-1, 0, 0, 0, 0, 0, 0}; return none; }
    Gdiplus::Bitmap bmp(w, h, PixelFormat32bppARGB);
    Gdiplus::Graphics g(&bmp);
    g.SetSmoothingMode(Gdiplus::SmoothingModeAntiAlias);
    g.TranslateTransform(float(-x0), float(-y0));
    if (s > 0) {
        Gdiplus::Pen pen(Gdiplus::Color(255, 255, 255, 255), s * 2);
        pen.SetLineJoin(Gdiplus::LineJoinRound);
        g.DrawPath(&pen, &path);
    } else {
        Gdiplus::SolidBrush br(Gdiplus::Color(255, 255, 255, 255));
        g.FillPath(&br, &path);
    }
    Gdiplus::BitmapData d;
    Gdiplus::Rect r(0, 0, w, h);
    if (bmp.LockBits(&r, Gdiplus::ImageLockModeRead, PixelFormat32bppARGB, &d) != Gdiplus::Ok) return q;
    Page& p = *g_page[std::size_t(page)];
    for (int j = 0; j < h; ++j) {
        auto const* src = reinterpret_cast<DWORD const*>(static_cast<char const*>(d.Scan0) + j * d.Stride);
        unsigned char* dst = &p.a[std::size_t(y + j) * kPage + x];
        for (int i = 0; i < w; ++i) dst[i] = (unsigned char)(src[i] >> 24);
    }
    bmp.UnlockBits(&d);
    p.x0 = std::min(p.x0, x); p.y0 = std::min(p.y0, y); p.x1 = std::max(p.x1, x + w); p.y1 = std::max(p.y1, y + h);
    q = Cell {short(page), short(x), short(y), short(w), short(h), short(x0), short(y0)};
    return q;
}

// ------------------------------------------------------------------------------------------------ texts, pictures, addons
struct Glyph { short page; float x0, y0, x1, y1, u0, v0, u1, v1; DWORD c; };
struct Item {
    bool text, vis = true, dead = false;
    float x = 0, y = 0;
    explicit Item(bool t) : text(t) {}
    virtual ~Item() {}
};
struct Text : Item {
    std::string s;
    std::vector<std::wstring> fonts {L"Arial"};
    float size = 12, stroke = 0, pad = 0;
    int style = 0;
    bool right = false, bottom = false, bg = false;
    DWORD col = 0xFFFFFFFF, back = 0xFF000000, edge = 0xFF000000;
    bool measured = false;                               // w and h hold
    float w = 0, h = 0;
    unsigned sheets = 0;                                 // the letters hold for these sheets (0: not laid out)
    float phase = -1;
    std::vector<Glyph> g;
    Font* font = nullptr;
    Text() : Item(true) {}
};
struct Prim : Item {
    float w = 0, h = 0, ru = 1, rv = 1;
    DWORD col = 0xFFFFFFFF;
    bool fit = true;
    std::string path;
    Tex* tex = nullptr;                                  // what it should show; `shown` stays up until that has been read
    Tex* shown = nullptr;
    Prim() : Item(false) {}
};
struct Ctx {
    int id = 0;
    std::string name;
    double order = 0;
    bool open = true, dirty = true;
    std::unordered_map<std::string, Text*> texts;
    std::unordered_map<std::string, Prim*> prims;
    std::vector<std::unique_ptr<Item>> tl, pl;           // in the order they were made
    std::vector<Vtx> v;
    std::vector<Batch> b;
    bool waiting = false;                                // a picture of its is still being read
    double cost = 0;
};
std::vector<std::unique_ptr<Ctx>> g_ctx;                 // never taken out while the game runs, only used again

std::wstring lower(std::wstring s) { for (wchar_t& c : s) c = wchar_t(towlower(c)); return s; }
struct Piece { wchar_t c; DWORD col; };
void pieces(Text const& t, std::vector<Piece>& out) {    // without its colour codes
    std::wstring const w = wide(t.s.data(), t.s.size());
    DWORD const a = t.col & 0xFF000000u;
    DWORD col = t.col;
    out.reserve(w.size());
    for (std::size_t i = 0; i < w.size(); ++i) {
        if (w[i] == L'\\' && i + 2 < w.size() && w[i + 1] == L'c') {
            if (w[i + 2] == L'r') { col = t.col; i += 2; continue; }
            if (w[i + 2] == L's' && i + 3 < w.size() && w[i + 3] == L'(') {
                std::size_t const end = w.find(L')', i);
                unsigned r = 0, g = 0, b = 0;
                if (end != std::wstring::npos && end - i < 24 && std::swscanf(w.c_str() + i, L"\\cs(%u,%u,%u)", &r, &g, &b) == 3) {
                    col = a | (r & 255) << 16 | (g & 255) << 8 | (b & 255);
                    i = end;
                    continue;
                }
            }
        }
        if (w[i] != L'\r') out.push_back({w[i], col});
    }
}
Font* text_font(Text& t) {
    if (t.font) return t.font;
    std::wstring const* pick = &t.fonts[0];
    static std::map<std::wstring, bool> known;
    for (std::wstring const& n : t.fonts) {
        auto it = known.find(lower(n));
        if (it == known.end()) it = known.emplace(lower(n), has_family(n)).first;
        if (it->second) { pick = &n; break; }
    }
    return t.font = font_get(*pick, t.size * 96 / 72, t.style);
}
void text_measure(Text& t) {
    if (t.measured) return;
    t.measured = true;
    Font* f = text_font(t);
    if (!f) { t.w = t.h = 0; return; }
    static std::vector<Piece> p;
    p.clear();
    pieces(t, p);
    float x = 0, most = 0;
    int lines = p.empty() ? 0 : 1;
    for (Piece const& q : p) {
        if (q.c == L'\n') { most = std::max(most, x); x = 0; ++lines; continue; }
        x += advance(*f, q.c);
    }
    most = std::max(most, x);
    t.w = std::ceil(most + t.stroke * 2 + 0.5f);
    t.h = std::ceil(float(lines) * f->line + t.stroke * 2 + 0.5f);
}
void text_layout(Text& t, float phase) {                 // the letters, from the text's own corner, in the screen's pixels
    text_measure(t);
    if (t.sheets == g_sheets && t.phase == phase) return;
    t.sheets = g_sheets; t.phase = phase;
    t.g.clear();
    Font* f = t.font;
    bool const fill = (t.col >> 24) != 0, edge = t.stroke > 0 && (t.edge >> 24) != 0;
    if (!f || (!fill && !edge)) return;
    static std::vector<Piece> p;
    p.clear();
    pieces(t, p);
    float x = t.stroke, y = t.stroke;
    float const k = 1.0f / kPage;
    for (Piece const& q : p) {
        if (q.c == L'\n') { x = t.stroke; y += f->line; continue; }
        float const adv = advance(*f, q.c);
        if (q.c > 32 && q.c != 0xA0) {
            float const px = x * g_scale + phase, fx = std::floor(px);
            float const py = std::floor(y * g_scale + 0.5f);
            int const ph = std::min(7, int((px - fx) * 8)) & ~1;       // (quarters are enough)
            for (int pass = edge ? 0 : 1; pass < (fill ? 2 : 1); ++pass) {
                Cell const& c = cell_get(*f, q.c, ph, pass ? 0.0f : t.stroke);
                if (c.page < 0) continue;
                float const gx = fx + c.ox, gy = py + c.oy;
                t.g.push_back({c.page, gx, gy, gx + c.w, gy + c.h, c.x * k, c.y * k, (c.x + c.w) * k, (c.y + c.h) * k, pass ? q.col : t.edge});
            }
        }
        x += adv;
    }
}

struct Out {
    Ctx& c;
    float W, H;
    void quad(Tex* tex, int page, bool linear, bool wrap, float x0, float y0, float x1, float y1, float u0, float v0, float u1, float v1, DWORD col) {
        if (x1 <= 0 || y1 <= 0 || x0 >= W || y0 >= H || !(col >> 24)) return;
        if (c.b.empty() || c.b.back().tex != tex || c.b.back().page != page || c.b.back().linear != linear || c.b.back().wrap != wrap)
            c.b.push_back({tex, page, linear, wrap, unsigned(c.v.size()), 0});
        x0 -= 0.5f; y0 -= 0.5f; x1 -= 0.5f; y1 -= 0.5f;
        Vtx const a {x0, y0, 0, 1, col, u0, v0}, b {x1, y0, 0, 1, col, u1, v0}, d {x0, y1, 0, 1, col, u0, v1}, e {x1, y1, 0, 1, col, u1, v1};
        Vtx const six[6] = {a, b, d, d, b, e};
        c.v.insert(c.v.end(), six, six + 6);
        c.b.back().count += 6;
    }
    void box(float x0, float y0, float x1, float y1, DWORD col) { float const m = 4.0f / kPage; quad(nullptr, 0, false, false, x0, y0, x1, y1, m, m, m, m, col); }
};
void sweep(std::vector<std::unique_ptr<Item>>& l) {
    l.erase(std::remove_if(l.begin(), l.end(), [](std::unique_ptr<Item> const& i) { return i->dead; }), l.end());
}
void build(Ctx& c, float W, float H) {                   // (locked, on the game's drawing thread)
    double const t0 = us();
    c.dirty = false; c.waiting = false;
    c.v.clear(); c.b.clear();
    sweep(c.pl); sweep(c.tl);
    Out o {c, W, H};
    if (g_page.empty()) { int a, b, d; sheet_room(1, 1, a, b, d); }
    for (auto& i : c.pl) {
        Prim& p = static_cast<Prim&>(*i);
        if (p.tex && p.tex != p.shown) {                 // the new picture once it can be drawn; till then the one before
            if (p.tex->state >= 3) { tex_drop(p.shown); p.shown = p.tex; ++p.shown->refs; }
            else if (p.vis) c.waiting = true;
        }
        if (!p.vis) continue;
        Tex* const t = p.shown;
        if (t && t->state == 4) continue;                // (can't be read)
        if (p.tex && !t) continue;                       // (nothing to show yet)
        float w = p.w, h = p.h;
        if (t && p.fit) { w = float(t->w); h = float(t->h); }
        float const x0 = std::floor(p.x * g_scale + 0.5f), y0 = std::floor(p.y * g_scale + 0.5f);
        float const x1 = std::floor((p.x + w) * g_scale + 0.5f), y1 = std::floor((p.y + h) * g_scale + 0.5f);
        if (!t) { o.box(x0, y0, x1, y1, p.col); continue; }
        bool const same = std::fabs(x1 - x0 - t->w * p.ru) < 0.5f && std::fabs(y1 - y0 - t->h * p.rv) < 0.5f;
        o.quad(t, -1, !same, p.ru != 1 || p.rv != 1, x0, y0, x1, y1, 0, 0, p.ru, p.rv, p.col);
    }
    for (auto& i : c.tl) {
        Text& t = static_cast<Text&>(*i);
        if (!t.vis) continue;
        text_measure(t);
        // Windower: justified to the right, the box ends where the text is put; otherwise it begins there
        float const bw = t.w + t.pad * 2, bh = t.h + t.pad * 2;
        float const x = t.right ? t.x - bw : t.x, y = t.bottom ? t.y - bh : t.y;
        float const sx = x * g_scale, sy = y * g_scale;
        if (sx >= W || sy >= H || (x + bw) * g_scale <= 0 || (y + bh) * g_scale <= 0) continue;
        if (t.bg && !t.s.empty()) o.box(std::floor(sx + 0.5f), std::floor(sy + 0.5f), std::floor((x + bw) * g_scale + 0.5f), std::floor((y + bh) * g_scale + 0.5f), t.back);
        float const tx = (x + t.pad) * g_scale, ty = std::floor((y + t.pad) * g_scale + 0.5f), fx = std::floor(tx);
        text_layout(t, tx - fx);
        for (Glyph const& g : t.g) o.quad(nullptr, g.page, false, false, fx + g.x0, ty + g.y0, fx + g.x1, ty + g.y1, g.u0, g.v0, g.u1, g.v1, g.c);
    }
    c.cost = us() - t0;
}

// ------------------------------------------------------------------------------------------------ if the game stops
// A small file stands in the temp folder from the first start until half a minute of drawing went well. Two of them left behind by
// games that are gone mean: it stopped while this was starting, twice. Then this stays off until it's asked for again.
std::wstring g_mark;
bool g_dead = false;
double g_begun = 0;
std::wstring temp_dir() { wchar_t b[MAX_PATH] = {}; DWORD const n = GetTempPathW(MAX_PATH, b); return n && n < MAX_PATH ? std::wstring(b) : std::wstring(); }
int marks(bool wipe) {                                   // how many were left behind
    std::wstring const dir = temp_dir();
    WIN32_FIND_DATAW d;
    HANDLE const h = FindFirstFileW((dir + L"easel_run_*.txt").c_str(), &d);
    if (h == INVALID_HANDLE_VALUE) return 0;
    int n = 0;
    do {
        DWORD const pid = DWORD(std::wcstoul(d.cFileName + 10, nullptr, 10));
        DWORD code = 0;
        HANDLE const p = OpenProcess(PROCESS_QUERY_INFORMATION, FALSE, pid);
        bool const alive = p && GetExitCodeProcess(p, &code) && code == STILL_ACTIVE;
        if (p) CloseHandle(p);
        if (alive) continue;
        ++n;
        if (wipe) DeleteFileW((dir + d.cFileName).c_str());
    } while (FindNextFileW(h, &d));
    FindClose(h);
    return n;
}
void mark_begin() {
    g_mark = temp_dir() + L"easel_run_" + std::to_wstring(GetCurrentProcessId()) + L".txt";
    HANDLE const f = CreateFileW(g_mark.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS, 0, nullptr);
    if (f != INVALID_HANDLE_VALUE) CloseHandle(f);
    g_begun = us();
}
void mark_end() { DeleteFileW(g_mark.c_str()); g_mark.clear(); marks(true); }

// ------------------------------------------------------------------------------------------------ the game's drawing thread
IDirect3DDevice8* g_dev = nullptr;
double g_us = 0, g_us_max = 0;
unsigned g_quads = 0, g_batches = 0;
long g_drawn = 0, g_errors = 0;
DWORD g_seen = 0;
int g_rt_w = 0, g_rt_h = 0;

void new_device(IDirect3DDevice8* d) {                   // what was on the old one is gone with it
    g_dev = d;
    for (auto& p : g_page) { p->t = nullptr; p->x0 = p->y0 = 0; p->x1 = p->y1 = kPage; }
    for (auto& q : g_tex) { Tex& t = *q.second; if (t.state == 3) { t.t = nullptr; t.state = 0; g_todo.push_back(&t); } }
    g_tex_bytes = 0;
    if (g_wake) SetEvent(g_wake);
    for (auto& c : g_ctx) c->dirty = true;
}
void send_sheets(IDirect3DDevice8* d) {
    for (auto& up : g_page) {
        Page& p = *up;
        if (!p.t) {
            if (FAILED(d->CreateTexture(kPage, kPage, 1, 0, D3DFMT_A8R8G8B8, D3DPOOL_MANAGED, &p.t))) { p.t = nullptr; continue; }
            p.x0 = p.y0 = 0; p.x1 = p.y1 = kPage;
        }
        if (p.x1 <= p.x0 || p.y1 <= p.y0) continue;
        RECT const r {p.x0, p.y0, p.x1, p.y1};
        D3DLOCKED_RECT l;
        if (FAILED(p.t->LockRect(0, &l, &r, 0))) continue;
        for (int y = p.y0; y < p.y1; ++y) {
            auto* o = reinterpret_cast<DWORD*>(static_cast<char*>(l.pBits) + (y - p.y0) * l.Pitch);
            unsigned char const* a = &p.a[std::size_t(y) * kPage + p.x0];
            for (int x = 0; x < p.x1 - p.x0; ++x) o[x] = DWORD(a[x]) << 24 | 0xFFFFFFu;
        }
        p.t->UnlockRect(0);
        p.x0 = p.y0 = kPage; p.x1 = p.y1 = 0;
    }
}
bool send_pictures(IDirect3DDevice8* d) {                // a few each frame, so a page full of them doesn't hold the game up
    long bytes = 0;
    bool any = false;
    DWORD const now = GetTickCount();
    static DWORD tidy = 0;
    bool const clean = now - tidy > 2000;
    if (clean) tidy = now;
    for (auto it = g_tex.begin(); it != g_tex.end();) {
        Tex& t = *it->second;
        if (t.state == 2 && bytes < 6 << 20) {
            IDirect3DTexture8* n = nullptr;
            D3DLOCKED_RECT l;
            if (SUCCEEDED(d->CreateTexture(UINT(t.w), UINT(t.h), 1, 0, D3DFMT_A8R8G8B8, D3DPOOL_MANAGED, &n)) && SUCCEEDED(n->LockRect(0, &l, nullptr, 0))) {
                for (int y = 0; y < t.h; ++y) std::memcpy(static_cast<char*>(l.pBits) + y * l.Pitch, &t.px[std::size_t(y) * t.w], std::size_t(t.w) * 4);
                n->UnlockRect(0);
                t.t = n; t.state = 3;
                g_tex_bytes += long(t.w) * t.h * 4;
                bytes += long(t.w) * t.h * 4;
            } else { if (n) n->Release(); t.state = 4; }
            std::vector<DWORD>().swap(t.px);
            any = true;
        }
        DWORD const idle = now - t.tick;
        // nobody shows it any more: kept a while (it often comes back), shorter when there are many
        if (clean && t.refs <= 0 && t.state != 1 && t.state != 0 && idle > (g_tex_bytes > 96 << 20 ? 3000u : g_tex_bytes > 32 << 20 ? 20000u : 90000u)) {
            if (t.t) { t.t->Release(); g_tex_bytes -= long(t.w) * t.h * 4; }
            it = g_tex.erase(it);
        } else ++it;
    }
    return any;
}
struct Saved {
    static constexpr D3DRENDERSTATETYPE rs[] = {D3DRS_ALPHABLENDENABLE, D3DRS_SRCBLEND, D3DRS_DESTBLEND, D3DRS_ZENABLE, D3DRS_ZWRITEENABLE, D3DRS_LIGHTING,
        D3DRS_CULLMODE, D3DRS_FOGENABLE, D3DRS_ALPHATESTENABLE, D3DRS_STENCILENABLE, D3DRS_SPECULARENABLE, D3DRS_COLORVERTEX, D3DRS_FILLMODE, D3DRS_SHADEMODE,
        D3DRS_COLORWRITEENABLE, D3DRS_BLENDOP, D3DRS_WRAP0};
    static constexpr DWORD rv[] = {TRUE, D3DBLEND_SRCALPHA, D3DBLEND_INVSRCALPHA, D3DZB_FALSE, FALSE, FALSE, D3DCULL_NONE, FALSE, FALSE, FALSE, FALSE, TRUE,
        D3DFILL_SOLID, D3DSHADE_GOURAUD, 0xF, D3DBLENDOP_ADD, 0};
    static constexpr D3DTEXTURESTAGESTATETYPE ts[] = {D3DTSS_COLOROP, D3DTSS_COLORARG1, D3DTSS_COLORARG2, D3DTSS_ALPHAOP, D3DTSS_ALPHAARG1, D3DTSS_ALPHAARG2,
        D3DTSS_MINFILTER, D3DTSS_MAGFILTER, D3DTSS_MIPFILTER, D3DTSS_ADDRESSU, D3DTSS_ADDRESSV, D3DTSS_TEXCOORDINDEX, D3DTSS_TEXTURETRANSFORMFLAGS};
    static constexpr DWORD tv[] = {D3DTOP_MODULATE, D3DTA_TEXTURE, D3DTA_DIFFUSE, D3DTOP_MODULATE, D3DTA_TEXTURE, D3DTA_DIFFUSE,
        D3DTEXF_POINT, D3DTEXF_POINT, D3DTEXF_NONE, D3DTADDRESS_CLAMP, D3DTADDRESS_CLAMP, 0, D3DTTFF_DISABLE};
    static constexpr int nr = sizeof(rs) / sizeof(rs[0]), nt = sizeof(ts) / sizeof(ts[0]);
    IDirect3DDevice8* d;
    DWORD r[nr], t[nt], c1 = 0, a1 = 0, vs = 0, ps = 0;
    IDirect3DBaseTexture8* tex = nullptr;
    IDirect3DVertexBuffer8* vb = nullptr;
    UINT stride = 0;
    D3DVIEWPORT8 vp {};
    explicit Saved(IDirect3DDevice8* dev) : d(dev) {
        for (int i = 0; i < nr; ++i) d->GetRenderState(rs[i], &r[i]);
        for (int i = 0; i < nt; ++i) d->GetTextureStageState(0, ts[i], &t[i]);
        d->GetTextureStageState(1, D3DTSS_COLOROP, &c1); d->GetTextureStageState(1, D3DTSS_ALPHAOP, &a1);
        d->GetVertexShader(&vs); d->GetPixelShader(&ps); d->GetTexture(0, &tex); d->GetViewport(&vp);
        if (FAILED(d->GetStreamSource(0, &vb, &stride))) vb = nullptr;
        for (int i = 0; i < nr; ++i) d->SetRenderState(rs[i], rv[i]);
        for (int i = 0; i < nt; ++i) d->SetTextureStageState(0, ts[i], tv[i]);
        d->SetTextureStageState(1, D3DTSS_COLOROP, D3DTOP_DISABLE); d->SetTextureStageState(1, D3DTSS_ALPHAOP, D3DTOP_DISABLE);
        d->SetVertexShader(D3DFVF_XYZRHW | D3DFVF_DIFFUSE | D3DFVF_TEX1); d->SetPixelShader(0);
    }
    ~Saved() {
        for (int i = 0; i < nr; ++i) d->SetRenderState(rs[i], r[i]);
        for (int i = 0; i < nt; ++i) d->SetTextureStageState(0, ts[i], t[i]);
        d->SetTextureStageState(1, D3DTSS_COLOROP, c1); d->SetTextureStageState(1, D3DTSS_ALPHAOP, a1);
        d->SetVertexShader(vs); d->SetPixelShader(ps); d->SetTexture(0, tex); d->SetViewport(&vp);
        if (vb) { d->SetStreamSource(0, vb, stride); vb->Release(); }
        if (tex) tex->Release();
    }
};
constexpr D3DRENDERSTATETYPE Saved::rs[]; constexpr DWORD Saved::rv[]; constexpr D3DTEXTURESTAGESTATETYPE Saved::ts[]; constexpr DWORD Saved::tv[];

void draw(IDirect3DDevice8* d) {
    bool bb = false;
    int w = 0, h = 0;
    IDirect3DSurface8 *rt = nullptr, *back = nullptr;
    if (SUCCEEDED(d->GetRenderTarget(&rt)) && rt) {
        D3DSURFACE_DESC q {};
        if (SUCCEEDED(rt->GetDesc(&q))) { w = int(q.Width); h = int(q.Height); }
        if (SUCCEEDED(d->GetBackBuffer(0, D3DBACKBUFFER_TYPE_MONO, &back)) && back) bb = rt == back;
    }
    if (back) back->Release();
    if (rt) rt->Release();
    static DWORD last = 0;
    DWORD const now = GetTickCount();
    if (bb) last = now;
    else if (now - last < 500) return;                   // the game ends several scenes a frame: ours goes on the one that is shown
    if (w <= 0 || h <= 0) return;
    double const t0 = us();
    Guard g;
    ++g_frame; g_seen = now;
    if (d != g_dev) new_device(d);
    if (g_rt_w != w || g_rt_h != h) { g_rt_w = w; g_rt_h = h; for (auto& c : g_ctx) c->dirty = true; }
    float const k = g_ui_w > 0 ? float(w) / g_ui_w : 1.0f;
    if (std::fabs(k - g_scale) > 0.001f) { g_scale = k; sheets_wipe(); for (auto& c : g_ctx) c->dirty = true; }
    bool const fresh = send_pictures(d);
    if (g_full) { g_full = false; sheets_wipe(); for (auto& c : g_ctx) c->dirty = true; }
    static std::vector<Ctx*> l;
    l.clear();
    for (auto& c : g_ctx) if (c->open) l.push_back(c.get());
    std::stable_sort(l.begin(), l.end(), [](Ctx const* a, Ctx const* b) { return a->order < b->order; });
    bool any = false;
    for (Ctx* c : l) {
        if (c->dirty || (fresh && c->waiting)) build(*c, float(w), float(h));
        any = any || !c->v.empty();
    }
    send_sheets(d);
    g_quads = g_batches = 0;
    if (any) {
        Saved s(d);
        D3DVIEWPORT8 vp {0, 0, DWORD(w), DWORD(h), 0.0f, 1.0f};
        d->SetViewport(&vp);
        IDirect3DTexture8* cur = nullptr;
        bool lin = false, wrap = false;
        for (Ctx* c : l)
            for (Batch const& b : c->b) {
                IDirect3DTexture8* const t = b.tex ? b.tex->t : b.page < int(g_page.size()) ? g_page[std::size_t(b.page)]->t : nullptr;
                if (!t) continue;
                if (t != cur) { d->SetTexture(0, t); cur = t; }
                if (b.linear != lin) { lin = b.linear; DWORD const f = lin ? D3DTEXF_LINEAR : D3DTEXF_POINT; d->SetTextureStageState(0, D3DTSS_MINFILTER, f); d->SetTextureStageState(0, D3DTSS_MAGFILTER, f); }
                if (b.wrap != wrap) { wrap = b.wrap; DWORD const f = wrap ? D3DTADDRESS_WRAP : D3DTADDRESS_CLAMP; d->SetTextureStageState(0, D3DTSS_ADDRESSU, f); d->SetTextureStageState(0, D3DTSS_ADDRESSV, f); }
                for (unsigned i = 0; i < b.count; i += 60000) d->DrawPrimitiveUP(D3DPT_TRIANGLELIST, std::min(60000u, b.count - i) / 3, &c->v[b.first + i], sizeof(Vtx));
                g_quads += b.count / 6; ++g_batches;
            }
    }
    ++g_drawn;
    if (!g_mark.empty() && us() - g_begun > 30e6) mark_end();
    g_us = us() - t0;
    g_us_max = std::max(g_us_max, g_us);
}

// after Windower (FrontHook.h), or in nui's place when that isn't possible
void* g_waiting = nullptr;
int g_missed = 0;
bool g_in = false, g_off = false;
void safe_draw(void* d) {
    if (!front::readable(d, 4)) return;
    try { draw(static_cast<IDirect3DDevice8*>(d)); } catch (...) { ++g_errors; }
}
void __attribute__((force_align_arg_pointer)) __cdecl at_end(void*) {
    void* const d = g_waiting;
    if (!d) return;
    g_waiting = nullptr; g_missed = 0;
    safe_draw(d);
}
void UIHOOK_ALIGN_STACK __cdecl at_ui(void*, void*, void* device) {
    if (!device) return;
    if (g_waiting) { g_waiting = nullptr; if (++g_missed > 20) { g_off = true; front::say("the end of the frame never came"); } }
    if (!g_off && !g_in) {
        g_in = front::install(device) && front::join(&at_end, -10);       // (low, so other clients can go over it)
        if (g_in) front::say("over Windower"); else g_off = true;
    }
    if (g_in && !g_off) { g_waiting = device; return; }
    safe_draw(device);
}

// ------------------------------------------------------------------------------------------------ Lua
Ctx* ctx_of(lua_State* L) {                              // (each function knows its addon: upvalue 1)
    int const id = int(lua().tonumber(L, nui::kLuaGlobalsIndex - 1));
    return id >= 0 && id < int(g_ctx.size()) && g_ctx[std::size_t(id)]->open ? g_ctx[std::size_t(id)].get() : nullptr;
}
std::string str(lua_State* L, int i) { std::size_t n = 0; char const* s = lua().tolstring(L, i, &n); return s ? std::string(s, n) : std::string(); }
float num(lua_State* L, int i) { double const v = lua().tonumber(L, i); return v - v == 0 ? float(std::max(-1e6, std::min(1e6, v))) : 0.0f; }
DWORD byte(lua_State* L, int i) { double const v = lua().tonumber(L, i); return v > 0 ? DWORD(std::min(255.0, v)) : 0; }
DWORD argb(lua_State* L, int i) { return byte(L, i) << 24 | byte(L, i + 1) << 16 | byte(L, i + 2) << 8 | byte(L, i + 3); }

template <typename F>
int with_text(lua_State* L, F f) {
    try {
        Guard g;
        Ctx* c = ctx_of(L);
        if (!c) return 0;
        auto it = c->texts.find(str(L, 1));
        if (it == c->texts.end()) return 0;
        return f(*c, *it->second);
    } catch (...) { ++g_errors; return 0; }
}
template <typename F>
int with_prim(lua_State* L, F f) {
    try {
        Guard g;
        Ctx* c = ctx_of(L);
        if (!c) return 0;
        auto it = c->prims.find(str(L, 1));
        if (it == c->prims.end()) return 0;
        return f(*c, *it->second);
    } catch (...) { ++g_errors; return 0; }
}
template <typename T>
void put(Ctx& c, Item& i, T& to, T const& v) { if (!(to == v)) { to = v; if (i.vis) c.dirty = true; } }
void again(Ctx& c, Text& t, bool font) { t.measured = false; t.sheets = 0; if (font) t.font = nullptr; if (t.vis) c.dirty = true; }

int __cdecl t_create(lua_State* L) {
    try {
        Guard g;
        Ctx* c = ctx_of(L);
        if (!c) return 0;
        std::string const n = str(L, 1);
        auto it = c->texts.find(n);
        if (it != c->texts.end()) { it->second->dead = true; it->second->vis = false; }
        auto* t = new Text;
        c->tl.emplace_back(t);
        c->texts[n] = t;
        c->dirty = true;
    } catch (...) { ++g_errors; }
    return 0;
}
int __cdecl t_delete(lua_State* L) { return with_text(L, [&](Ctx& c, Text& t) { t.dead = true; if (t.vis) c.dirty = true; t.vis = false; c.texts.erase(str(L, 1)); return 0; }); }
int __cdecl t_visible(lua_State* L) { return with_text(L, [&](Ctx& c, Text& t) { bool const v = lua().toboolean(L, 2); if (v != t.vis) { t.vis = v; c.dirty = true; } return 0; }); }
int __cdecl t_text(lua_State* L) { return with_text(L, [&](Ctx& c, Text& t) { std::string s = str(L, 2); if (s != t.s) { t.s.swap(s); again(c, t, false); } return 0; }); }
int __cdecl t_place(lua_State* L) { return with_text(L, [&](Ctx& c, Text& t) { put(c, t, t.x, num(L, 2)); put(c, t, t.y, num(L, 3)); return 0; }); }
int __cdecl t_size(lua_State* L) { return with_text(L, [&](Ctx& c, Text& t) { float const v = std::min(300.0f, std::max(0.1f, num(L, 2))); if (v != t.size) { t.size = v; again(c, t, true); } return 0; }); }
int __cdecl t_font(lua_State* L) {
    return with_text(L, [&](Ctx& c, Text& t) {
        std::vector<std::wstring> l;
        for (int i = 2; i <= lua().gettop(L); ++i) { std::string const s = str(L, i); if (!s.empty()) l.push_back(wide(s.data(), s.size())); }
        if (!l.empty() && l != t.fonts) { t.fonts.swap(l); again(c, t, true); }
        return 0;
    });
}
int __cdecl t_color(lua_State* L) { return with_text(L, [&](Ctx& c, Text& t) { DWORD const v = argb(L, 2); if (v != t.col) { t.col = v; t.sheets = 0; if (t.vis) c.dirty = true; } return 0; }); }
int __cdecl t_edge(lua_State* L) { return with_text(L, [&](Ctx& c, Text& t) { DWORD const v = argb(L, 2); if (v != t.edge) { t.edge = v; t.sheets = 0; if (t.vis) c.dirty = true; } return 0; }); }
int __cdecl t_stroke(lua_State* L) { return with_text(L, [&](Ctx& c, Text& t) { float const v = std::min(20.0f, std::max(0.0f, num(L, 2))); if (v != t.stroke) { t.stroke = v; again(c, t, false); } return 0; }); }
int __cdecl t_back(lua_State* L) { return with_text(L, [&](Ctx& c, Text& t) { put(c, t, t.back, argb(L, 2)); return 0; }); }
int __cdecl t_backon(lua_State* L) { return with_text(L, [&](Ctx& c, Text& t) { put(c, t, t.bg, lua().toboolean(L, 2) != 0); return 0; }); }
int __cdecl t_pad(lua_State* L) { return with_text(L, [&](Ctx& c, Text& t) { put(c, t, t.pad, num(L, 2)); return 0; }); }
int style(lua_State* L, int bit) { return with_text(L, [&](Ctx& c, Text& t) { int const v = lua().toboolean(L, 2) ? t.style | bit : t.style & ~bit; if (v != t.style) { t.style = v; again(c, t, true); } return 0; }); }
int __cdecl t_bold(lua_State* L) { return style(L, 1); }
int __cdecl t_italic(lua_State* L) { return style(L, 2); }
int __cdecl t_right(lua_State* L) { return with_text(L, [&](Ctx& c, Text& t) { put(c, t, t.right, lua().toboolean(L, 2) != 0); return 0; }); }
int __cdecl t_bottom(lua_State* L) { return with_text(L, [&](Ctx& c, Text& t) { put(c, t, t.bottom, lua().toboolean(L, 2) != 0); return 0; }); }
int __cdecl t_where(lua_State* L) { return with_text(L, [&](Ctx&, Text& t) { lua().pushnumber(L, t.x); lua().pushnumber(L, t.y); return 2; }); }
int __cdecl t_extents(lua_State* L) { return with_text(L, [&](Ctx&, Text& t) { text_measure(t); lua().pushnumber(L, t.w + t.pad * 2); lua().pushnumber(L, t.h + t.pad * 2); return 2; }); }

int __cdecl p_create(lua_State* L) {
    try {
        Guard g;
        Ctx* c = ctx_of(L);
        if (!c) return 0;
        std::string const n = str(L, 1);
        auto it = c->prims.find(n);
        if (it != c->prims.end()) { Prim& o = *it->second; o.dead = true; o.vis = false; tex_drop(o.tex); tex_drop(o.shown); o.tex = o.shown = nullptr; }
        auto* p = new Prim;
        c->pl.emplace_back(p);
        c->prims[n] = p;
        c->dirty = true;
    } catch (...) { ++g_errors; }
    return 0;
}
int __cdecl p_delete(lua_State* L) {
    return with_prim(L, [&](Ctx& c, Prim& p) { p.dead = true; if (p.vis) c.dirty = true; p.vis = false; tex_drop(p.tex); tex_drop(p.shown); p.tex = p.shown = nullptr; c.prims.erase(str(L, 1)); return 0; });
}
int __cdecl p_visible(lua_State* L) { return with_prim(L, [&](Ctx& c, Prim& p) { bool const v = lua().toboolean(L, 2); if (v != p.vis) { p.vis = v; c.dirty = true; } return 0; }); }
int __cdecl p_place(lua_State* L) { return with_prim(L, [&](Ctx& c, Prim& p) { put(c, p, p.x, num(L, 2)); put(c, p, p.y, num(L, 3)); return 0; }); }
int __cdecl p_size(lua_State* L) { return with_prim(L, [&](Ctx& c, Prim& p) { put(c, p, p.w, num(L, 2)); put(c, p, p.h, num(L, 3)); return 0; }); }
int __cdecl p_color(lua_State* L) { return with_prim(L, [&](Ctx& c, Prim& p) { put(c, p, p.col, argb(L, 2)); return 0; }); }
int __cdecl p_fit(lua_State* L) { return with_prim(L, [&](Ctx& c, Prim& p) { put(c, p, p.fit, lua().toboolean(L, 2) != 0); return 0; }); }
int __cdecl p_repeat(lua_State* L) { return with_prim(L, [&](Ctx& c, Prim& p) { put(c, p, p.ru, num(L, 2)); put(c, p, p.rv, num(L, 3)); return 0; }); }
int __cdecl p_texture(lua_State* L) {
    return with_prim(L, [&](Ctx& c, Prim& p) {
        std::string const s = str(L, 2);
        Tex* n = s.empty() ? nullptr : tex_get(s);
        if (n == p.tex) { tex_drop(n); return 0; }
        tex_drop(p.tex);
        p.tex = n; p.path = s;
        if (!n) { tex_drop(p.shown); p.shown = nullptr; }
        if (p.vis) c.dirty = true;
        return 0;
    });
}
struct Fn { char const* n; lua_CFunction f; };
Fn const kText[] = {{"create", t_create}, {"delete", t_delete}, {"set_visibility", t_visible}, {"set_text", t_text}, {"set_location", t_place}, {"set_font_size", t_size},
    {"set_font", t_font}, {"set_color", t_color}, {"set_stroke_color", t_edge}, {"set_stroke_width", t_stroke}, {"set_bg_color", t_back}, {"set_bg_visibility", t_backon},
    {"set_bg_border_size", t_pad}, {"set_bold", t_bold}, {"set_italic", t_italic}, {"set_right_justified", t_right}, {"set_bottom_justified", t_bottom},
    {"get_location", t_where}, {"get_extents", t_extents}};
Fn const kPrim[] = {{"create", p_create}, {"delete", p_delete}, {"set_visibility", p_visible}, {"set_position", p_place}, {"set_size", p_size}, {"set_color", p_color},
    {"set_fit_to_texture", p_fit}, {"set_repeat", p_repeat}, {"set_texture", p_texture}};

std::vector<std::string> g_names;
UiBus* g_bus = nullptr;
int g_slot = -1;
// start(ui w, ui h) -> ok, why, again?   joins the game's frame (once a game window)
int __cdecl l_start(lua_State* L) {
    float const w = num(L, 1), h = num(L, 2);
    Guard g;
    if (w > 0) { g_ui_w = w; g_ui_h = h; }
    if (g_dead) { lua().pushboolean(L, 0); lua().pushstring(L, "it gave up in this game window"); return 2; }
    if (g_slot < 0 && g_mark.empty()) {
        if (marks(false) >= 2) { lua().pushboolean(L, 0); lua().pushstring(L, "the game stopped twice while it was starting. To try again: //easel reset"); return 2; }
        mark_begin();
    }
    if (!g_gdip) {
        Gdiplus::GdiplusStartupInput in;
        if (Gdiplus::GdiplusStartup(&g_gdip, &in, nullptr) != Gdiplus::Ok) { g_gdip = 0; lua().pushboolean(L, 0); lua().pushstring(L, "GDI+ didn't start"); return 2; }
        g_ruler.reset(new Gdiplus::Bitmap(1, 1, PixelFormat24bppRGB));
        g_rg.reset(new Gdiplus::Graphics(g_ruler.get()));
        g_rg->SetTextRenderingHint(Gdiplus::TextRenderingHintAntiAlias);
        g_wake = CreateEventA(nullptr, FALSE, FALSE, nullptr);
    }
    if (g_slot >= 0) { lua().pushboolean(L, 1); return 1; }
    if (!g_bus) g_bus = uihook_attach();
    int const r = g_bus ? uihook_join(g_bus, &at_ui, nullptr, "easel") : UIHOOK_JOIN_NO_BUS;
    if (r < 0) {
        lua().pushboolean(L, 0);
        lua().pushstring(L, r == UIHOOK_JOIN_RETRY ? "the game's drawing code wasn't found" : "the place in the game's frame is taken");
        lua().pushboolean(L, r == UIHOOK_JOIN_RETRY);
        return 3;
    }
    g_slot = r;
    lua().pushboolean(L, 1);
    return 1;
}
// open(name) -> id, {text functions}, {picture functions}
int __cdecl l_open(lua_State* L) {
    std::string const n = str(L, 1);
    int id = -1;
    {
        Guard g;
        for (auto& c : g_ctx) if (!c->open && id < 0) id = c->id;
        if (id < 0) { g_ctx.emplace_back(new Ctx); id = int(g_ctx.size()) - 1; }
        Ctx& c = *g_ctx[std::size_t(id)];
        if (std::find(g_names.begin(), g_names.end(), n) == g_names.end()) g_names.push_back(n);
        c.id = id; c.name = n; c.open = true; c.dirty = true; c.order = 0;
    }
    lua().pushnumber(L, id);
    for (int pass = 0; pass < 2; ++pass) {
        lua().createtable(L, 0, 20);
        Fn const* f = pass ? kPrim : kText;
        int const k = pass ? int(sizeof(kPrim) / sizeof(Fn)) : int(sizeof(kText) / sizeof(Fn));
        for (int i = 0; i < k; ++i) { lua().pushnumber(L, id); lua().pushcclosure(L, f[i].f, 1); lua().setfield(L, -2, f[i].n); }
    }
    return 3;
}
int __cdecl l_close(lua_State* L) {
    Guard g;
    int const id = int(lua().tonumber(L, 1));
    if (id < 0 || id >= int(g_ctx.size())) return 0;
    Ctx& c = *g_ctx[std::size_t(id)];
    if (!c.open) return 0;
    c.open = false;
    for (auto& i : c.pl) { Prim& p = static_cast<Prim&>(*i); if (!p.dead) { tex_drop(p.tex); tex_drop(p.shown); } }
    c.texts.clear(); c.prims.clear(); c.tl.clear(); c.pl.clear(); c.v.clear(); c.b.clear();
    return 0;
}
int __cdecl l_order(lua_State* L) {
    Guard g;
    int const id = int(lua().tonumber(L, 1));
    if (id >= 0 && id < int(g_ctx.size())) g_ctx[std::size_t(id)]->order = lua().tonumber(L, 2);
    return 0;
}
int __cdecl l_screen(lua_State* L) { Guard g; float const w = num(L, 1), h = num(L, 2); if (w > 0 && h > 0) { g_ui_w = w; g_ui_h = h; } return 0; }
// status() -> one line, ms since it last drew, {addon = what its last list came to}
int __cdecl l_status(lua_State* L) {
    Guard g;
    char b[400];
    int n = 0; for (auto& c : g_ctx) n += c->open;
    std::snprintf(b, sizeof(b), "easel %s: %d addons, %u pieces in %u goes, %.2f ms a frame (most %.2f), %d letter sheets, %.0f MB of pictures, %s%s", kVersion, n, g_quads, g_batches,
        g_us / 1000, g_us_max / 1000, int(g_page.size()), double(g_tex_bytes) / 1048576, front::st().why, g_errors ? ", errors" : "");
    g_us_max = 0;
    lua().pushstring(L, b);
    lua().pushnumber(L, g_drawn ? double(GetTickCount() - g_seen) : -1);
    lua().createtable(L, 0, n);
    for (auto& c : g_ctx) if (c->open) {
        std::snprintf(b, sizeof(b), "%d pieces, %d goes, %.2f ms to build, order %.0f", int(c->v.size() / 6), int(c->b.size()), c->cost / 1000, c->order);
        lua().pushstring(L, b); lua().setfield(L, -2, c->name.c_str());
    }
    lua().pushnumber(L, double(g_errors));
    return 4;
}
int __cdecl l_giveup(lua_State*) { Guard g; g_dead = true; if (!g_mark.empty()) { DeleteFileW(g_mark.c_str()); g_mark.clear(); } return 0; }
int __cdecl l_reset(lua_State*) { Guard g; g_dead = false; marks(true); return 0; }
int __cdecl l_drawn(lua_State* L) { lua().pushnumber(L, double(g_drawn)); return 1; }
// every addon that was drawn by this in this game window, whether it is now or not: {name = is}
int __cdecl l_names(lua_State* L) {
    Guard g;
    lua().createtable(L, 0, int(g_names.size()));
    for (std::string const& n : g_names) {
        bool on = false;
        for (auto& c : g_ctx) on = on || (c->open && c->name == n);
        lua().pushboolean(L, on); lua().setfield(L, -2, n.c_str());
    }
    return 1;
}
int __cdecl l_us(lua_State* L) { lua().pushnumber(L, us()); return 1; }
}  // namespace

BOOL WINAPI DllMain(HINSTANCE, DWORD reason, LPVOID) {
    if (reason == DLL_PROCESS_ATTACH) { InitializeCriticalSection(&g_cs); QueryPerformanceFrequency(&g_qf); }
    return TRUE;
}
extern "C" __declspec(dllexport) int __cdecl luaopen_easel(lua_State* L);
// Addons can each bring a copy of this file. The first one loaded in a game window does the drawing for all of them: any other
// copy hands over to it, so there's one place in the frame and one order of windows. (The first stays until the game closes.)
static lua_CFunction first_copy() {
    char name[64];
    std::snprintf(name, sizeof(name), "Local\\DrayloEasel1_%lu", GetCurrentProcessId());
    HANDLE const m = CreateFileMappingA(INVALID_HANDLE_VALUE, nullptr, PAGE_READWRITE, 0, 64, name);
    if (!m) return &luaopen_easel;
    auto* const p = static_cast<void* volatile*>(MapViewOfFile(m, FILE_MAP_WRITE, 0, 0, 64));
    if (!p) { CloseHandle(m); return &luaopen_easel; }
    void* const was = InterlockedCompareExchangePointer(p, reinterpret_cast<void*>(&luaopen_easel), nullptr);
    UnmapViewOfFile(const_cast<void*>(static_cast<void const volatile*>(p)));
    if (was) { CloseHandle(m); return reinterpret_cast<lua_CFunction>(was); }
    return &luaopen_easel;                               // (the handle is never closed: the name lives as long as the game)
}
extern "C" __declspec(dllexport) int __cdecl luaopen_easel(lua_State* L) {
    if (!nui::bind_lua()) return 0;
    static lua_CFunction const first = first_copy();
    if (first != &luaopen_easel) return first(L);
    HMODULE self = nullptr;                              // stays until the game closes: other addons, and the frame itself, use it
    GetModuleHandleExA(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_PIN, reinterpret_cast<char const*>(&luaopen_easel), &self);
    Fn const k[] = {{"start", l_start}, {"open", l_open}, {"close", l_close}, {"order", l_order}, {"screen", l_screen}, {"status", l_status}, {"us", l_us}, {"names", l_names}, {"drawn", l_drawn}, {"giveup", l_giveup}, {"reset", l_reset}};
    lua().createtable(L, 0, 8);
    for (Fn const& f : k) { lua().pushcclosure(L, f.f, 0); lua().setfield(L, -2, f.n); }
    lua().pushstring(L, kVersion); lua().setfield(L, -2, "version");
    return 1;
}
