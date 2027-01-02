// lookdraw.h - draws an FFXI character or monster from the game's own model files, without the game: files for a race and gear
// numbers or for a monster's number, skeleton, standing or fighting pose, meshes, textures, and a plain software picture.
// Part of DressUpPlus (Draylo), BSD 3-Clause. From Anon's, with the monsters added.
// The file layouts are from our earlier renderer and the Vanalytics project (MIT, Copyright (c) 2026 Soverance Studios).
#pragma once
#include <emmintrin.h>
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <list>
#include <map>
#include <memory>
#include <string>
#include <functional>
#include <vector>

namespace lookdraw {
using Bytes = std::vector<unsigned char>;

struct View {                                                // reading that can't run off the end
    unsigned char const* d = nullptr; std::size_t n = 0;
    unsigned u8(std::size_t o) const { return o < n ? d[o] : 0u; }
    unsigned u16(std::size_t o) const { return o + 2 <= n ? static_cast<unsigned>(d[o] | d[o + 1] << 8) : 0u; }
    std::uint32_t u32(std::size_t o) const { std::uint32_t v = 0; if (o + 4 <= n) std::memcpy(&v, d + o, 4); return v; }
    float f(std::size_t o) const { float v = 0; if (o + 4 <= n) std::memcpy(&v, d + o, 4); return std::fabs(v) < 1e5f ? v : 0.0f; }      // (also when it isn't a number)
};
inline std::string word(View const& v, std::size_t o, std::size_t n) {
    std::string s;
    for (std::size_t i = 0; i < n && v.u8(o + i); ++i) s += static_cast<char>(v.u8(o + i));
    while (!s.empty() && s.back() == ' ') s.pop_back();
    std::size_t k = 0; while (k < s.size() && s[k] == ' ') ++k;
    return s.substr(k);
}

struct Bone { int parent; float q[4], t[3]; };
struct Track { std::uint32_t at[10]; float base[10]; int bone; };     // turn 4, place 3, size 3
struct Motion { std::string name; int frames = 0; std::vector<Track> tracks; std::vector<float> keys; };
struct Tri { int tex; int v[3]; float uv[6]; int kind; };      // kind: 1 to 3 hair, 4 face, 5 wrist, 6 trousers, 7 shins; other gear can hide those
struct Vert { unsigned ref[2]; float w[2], p[6], n[6]; };
struct Mesh { std::string name; unsigned flag = 0, cover = 0; bool mirror = false; std::vector<unsigned> table; std::vector<Vert> verts; std::vector<Tri> tris; std::vector<std::string> texs; };
struct Tex { int w = 0, h = 0; Bytes px; };
struct File { std::vector<Bone> bones; std::vector<Motion> motions; std::vector<Mesh> meshes; std::map<std::string, Tex> texs; };

inline void dxt(View const& v, std::size_t p, int w, int h, int kind, Bytes& out) {
    std::size_t const bs = kind == 1 ? 8 : 16;
    for (int by = 0; by < h; by += 4) for (int bx = 0; bx < w; bx += 4, p += bs) {
        if (p + bs > v.n) return;
        std::size_t const q = kind == 1 ? p : p + 8;
        unsigned const c0 = v.u16(q), c1 = v.u16(q + 2);
        int c[4][4];
        auto five = [](unsigned x, int* o) { o[0] = (x >> 11 & 31) * 255 / 31; o[1] = (x >> 5 & 63) * 255 / 63; o[2] = (x & 31) * 255 / 31; o[3] = 255; };
        five(c0, c[0]); five(c1, c[1]);
        bool const four = c0 > c1 || kind != 1;
        for (int i = 0; i < 3; ++i) { c[2][i] = four ? (2 * c[0][i] + c[1][i]) / 3 : (c[0][i] + c[1][i]) / 2; c[3][i] = four ? (c[0][i] + 2 * c[1][i]) / 3 : 0; }
        c[2][3] = 255; c[3][3] = four ? 255 : 0;
        int al[16]; for (int& a : al) a = 255;
        if (kind == 3) for (int i = 0; i < 16; ++i) al[i] = static_cast<int>(v.u8(p + i / 2) >> (i & 1) * 4 & 15) * 17;
        if (kind == 5) {
            int t[8] = {static_cast<int>(v.u8(p)), static_cast<int>(v.u8(p + 1))};
            if (t[0] > t[1]) for (int i = 1; i < 7; ++i) t[i + 1] = ((7 - i) * t[0] + i * t[1]) / 7;
            else { for (int i = 1; i < 5; ++i) t[i + 1] = ((5 - i) * t[0] + i * t[1]) / 5; t[6] = 0; t[7] = 255; }
            for (int i = 0; i < 16; ++i) al[i] = t[v.u16(p + 2 + i * 3 / 8) >> (i * 3 & 7) & 7];
        }
        std::uint32_t const bits = v.u32(q + 4);
        for (int i = 0; i < 16; ++i) {
            int const x = bx + (i & 3), y = by + (i >> 2);
            if (x >= w || y >= h) continue;
            int const* k = c[bits >> i * 2 & 3];
            unsigned char* o = &out[static_cast<std::size_t>(y * w + x) * 4];
            o[0] = static_cast<unsigned char>(k[0]); o[1] = static_cast<unsigned char>(k[1]); o[2] = static_cast<unsigned char>(k[2]);
            o[3] = static_cast<unsigned char>(kind == 1 ? k[3] : al[i]);
        }
    }
}
inline void read_texture(View const& v, File& f) {
    Tex t; std::string const name = word(v, 1, 16);
    t.w = static_cast<int>(v.u32(21)); t.h = static_cast<int>(v.u32(25));
    unsigned const bpp = v.u16(31);
    if (t.w < 1 || t.h < 1 || t.w > 2048 || t.h > 2048) return;
    t.px.assign(static_cast<std::size_t>(t.w) * t.h * 4, 0);
    if (v.u8(58) == 'T' || (v.u8(60) == 'D' && v.u8(59) == 'X')) {   // "1TXD": the kind, backwards
        int const kind = static_cast<int>(v.u8(57)) - '0';
        if (kind != 1 && kind != 3 && kind != 5) return;
        dxt(v, 69, t.w, t.h, kind, t.px);
    } else if (bpp == 8 || bpp == 32) {
        std::size_t const pal = 61, idx = pal + 1024;
        for (int y = 0; y < t.h; ++y) for (int x = 0; x < t.w; ++x) {
            std::size_t const n = static_cast<std::size_t>((t.h - 1 - y) * t.w + x);
            std::size_t const k = bpp == 8 ? pal + v.u8(idx + n) * 4 : 57 + n * 4;
            unsigned char* o = &t.px[static_cast<std::size_t>(y * t.w + x) * 4];
            unsigned const a = v.u8(k + 3) * 2;
            o[0] = static_cast<unsigned char>(v.u8(k + 2)); o[1] = static_cast<unsigned char>(v.u8(k + 1)); o[2] = static_cast<unsigned char>(v.u8(k));
            o[3] = static_cast<unsigned char>(a > 255 ? 255 : a);
        }
    } else return;
    f.texs[name] = std::move(t);
}
inline void read_bones(View const& v, File& f) {
    unsigned const n = v.u16(2);
    for (unsigned k = 0; k < n && k < 512; ++k) {
        std::size_t const o = 4 + k * 30; Bone b; b.parent = static_cast<int>(v.u8(o));
        for (int i = 0; i < 4; ++i) b.q[i] = v.f(o + 2 + i * 4);
        for (int i = 0; i < 3; ++i) b.t[i] = v.f(o + 18 + i * 4);
        f.bones.push_back(b);
    }
}
inline void read_motion(View const& v, std::string const& name, File& f, float when = 0) {      // when: 0 the first frame, 1 the last
    Motion m; m.name = name; m.frames = static_cast<int>(v.u16(4));
    unsigned const n = v.u16(2);
    for (unsigned k = 0; k < n && k < 512; ++k) {
        std::size_t const o = 10 + k * 84;
        if (v.u32(o + 4) & 0x80000000u) continue;
        Track t; t.bone = static_cast<int>(v.u32(o));
        static int const at[10] = {1, 2, 3, 4, 9, 10, 11, 15, 16, 17}, base[10] = {5, 6, 7, 8, 12, 13, 14, 18, 19, 20};
        for (int i = 0; i < 10; ++i) { t.at[i] = v.u32(o + at[i] * 4); t.base[i] = v.f(o + base[i] * 4); }
        for (int i = 0; i < 10; ++i) if (t.at[i]) { t.base[i] = v.f(10 + (t.at[i] + static_cast<std::uint32_t>(when * static_cast<float>(m.frames > 1 ? m.frames - 1 : 0) + 0.5f)) * 4); }
        m.tracks.push_back(t);
    }
    f.motions.push_back(std::move(m));
}
inline void read_mesh(View const& v, std::string const& name, File& f) {
    Mesh m; m.name = name; m.flag = v.u16(2); m.cover = v.u8(3); m.mirror = v.u16(4) != 0;
    std::size_t s[5], c[5];
    for (int k = 0; k < 5; ++k) { s[k] = static_cast<std::size_t>(v.u32(6 + k * 6)) * 2; c[k] = v.u16(10 + k * 6); }
    unsigned const w1 = v.u16(s[2]), w2 = v.u16(s[2] + 2), n = w1 + w2;
    if (n > 20000) return;
    bool const cloth = (m.flag & 0x7f) == 1;
    for (std::size_t i = 0; i < c[1]; ++i) m.table.push_back(v.u16(s[1] + i * 2));
    std::size_t p = s[4];
    for (unsigned i = 0; i < n; ++i) {
        Vert q {}; q.ref[0] = v.u16(s[3] + i * 4); q.ref[1] = v.u16(s[3] + i * 4 + 2);
        if (i < w1) {
            for (int k = 0; k < 3; ++k) { q.p[k] = v.f(p + k * 4); q.n[k] = cloth ? (k == 1 ? -1.0f : 0.0f) : v.f(p + 12 + k * 4); }
            q.w[0] = 1; p += cloth ? 12 : 24;
        } else {
            for (int k = 0; k < 3; ++k) {
                q.p[k] = v.f(p + k * 8); q.p[3 + k] = v.f(p + k * 8 + 4);
                if (!cloth) { q.n[k] = v.f(p + 32 + k * 8); q.n[3 + k] = v.f(p + 36 + k * 8); }
            }
            if (cloth) q.n[1] = -1;
            q.w[0] = v.f(p + 24); q.w[1] = v.f(p + 28); p += cloth ? 32 : 56;
        }
        m.verts.push_back(q);
    }
    int tex = -1, kind = 0;
    auto add = [&](unsigned a, unsigned b, unsigned e, float const* uv) {
        if (a == b || b == e || a == e || a >= n || b >= n || e >= n || m.tris.size() > 60000) return;
        Tri t; t.tex = tex; t.kind = kind; t.v[0] = static_cast<int>(a); t.v[1] = static_cast<int>(b); t.v[2] = static_cast<int>(e);
        std::memcpy(t.uv, uv, sizeof(t.uv)); m.tris.push_back(t);
    };
    std::size_t q = s[0]; std::size_t const end = q + c[0] * 2 < v.n ? q + c[0] * 2 : v.n;
    while (q + 2 <= end) {
        unsigned const cmd = v.u16(q);
        if ((cmd & 0x80f0) == 0x8010) { kind = v.u8(q + 15); q += 46; }
        else if ((cmd & 0x80f0) == 0x8000) { m.texs.push_back(word(v, q + 2, 16)); tex = static_cast<int>(m.texs.size()) - 1; q += 18; }
        else if (cmd == 0x54 || cmd == 0x43) {
            unsigned const k = v.u16(q + 2); q += 4;
            for (unsigned i = 0; i < k && q < end; ++i) {
                unsigned const a = v.u16(q), b = v.u16(q + 2), e = v.u16(q + 4); float uv[6] {}; q += 6;
                if (cmd == 0x54) { for (int j = 0; j < 6; ++j) uv[j] = v.f(q + j * 4); q += 24; } else q += 4;
                add(a, b, e, uv);
            }
        } else if (cmd == 0x5453 || cmd == 0x4353) {
            unsigned const k = v.u16(q + 2); q += 4;
            unsigned a = v.u16(q), b = v.u16(q + 2), e = v.u16(q + 4); float uv[6] {}; q += 6;
            bool const has = cmd == 0x5453;
            if (has) { for (int j = 0; j < 6; ++j) uv[j] = v.f(q + j * 4); q += 24; } else q += 4;
            add(a, b, e, uv);
            for (unsigned i = 0; i + 1 < k && q < end; ++i) {
                unsigned const z = v.u16(q); q += 2; float u[2] {};
                if (has) { u[0] = v.f(q); u[1] = v.f(q + 4); q += 8; }
                a = b; b = e; e = z;
                float const t[6] = {uv[2], uv[3], uv[4], uv[5], u[0], u[1]}; std::memcpy(uv, t, sizeof(uv));
                if (i % 2 == 0) { float const r[6] = {uv[2], uv[3], uv[0], uv[1], uv[4], uv[5]}; add(b, a, e, r); } else add(a, b, e, uv);
            }
        } else break;
    }
    f.meshes.push_back(std::move(m));
}
inline std::shared_ptr<File> read_file(std::string const& path) {
    Bytes d;
    if (FILE* h = std::fopen(path.c_str(), "rb")) {
        std::fseek(h, 0, SEEK_END); long const n = std::ftell(h); std::fseek(h, 0, SEEK_SET);
        if (n > 0 && n < 64 * 1024 * 1024) { d.resize(static_cast<std::size_t>(n)); if (std::fread(d.data(), 1, d.size(), h) != d.size()) d.clear(); }
        std::fclose(h);
    }
    if (d.empty()) return nullptr;
    auto f = std::make_shared<File>();
    View const all {d.data(), d.size()};
    for (std::size_t o = 0; o + 16 <= d.size();) {
        std::uint32_t const w = all.u32(o + 4); std::size_t const size = static_cast<std::size_t>(w >> 7 & 0x7ffff) * 16;
        if (size < 16) break;
        std::size_t const len = (size < d.size() - o ? size : d.size() - o) - 16;
        View const v {d.data() + o + 16, len}; std::string const name = word(all, o, 4);
        switch (w & 0x7f) {
        case 0x20: read_texture(v, *f); break;
        case 0x29: if (f->bones.empty()) read_bones(v, *f); break;
        case 0x2a: read_mesh(v, name, *f); break;
        case 0x2b: if (name.compare(0, 3, "idl") == 0 || name.compare(0, 3, "btl") == 0) read_motion(v, name, *f); break;
        default: break;
        }
        o += size;
    }
    return f;
}

struct Look { int model = -1, race = 1, face = 0, piece[5] {}, main = 0, sub = 0, ranged = 0, main_kind = 0, sub_kind = 0; bool fight = false, hollow = false; int play = 0; float when = 0; float turn = 0, tilt = 0; int w = 300, h = 360; std::uint32_t back = 0, glow = 0; };      // back, glow: 0xRRGGBB behind you (0: see-through); hollow: nobody in a helmet or hood that covers the hair; play: a special move, or -1 - n for swing n, at that many seconds

class Drawer {
    std::string root_;
    std::string over_;                                       // a folder with changed copies of some files (an XIPivot overlay): they count first
    std::string at(std::string const& p) const {
        if (!over_.empty()) if (FILE* h = std::fopen((over_ + p).c_str(), "rb")) { std::fclose(h); return over_ + p; }
        return root_ + p;
    }
    std::vector<std::uint32_t> path_;                        // the game's index: number -> which file (0: none)
    int fit_of_ = -1; float fit_h_ = 1, fit_r_ = 1, fit_floor_ = 0;      // the monster drawn last
    std::vector<float> zb_, behind_; std::vector<std::uint32_t> im_; float behind_of_[5] {};
    static float lower(float x) { float const t = static_cast<float>(static_cast<int>(x)); return t > x ? t - 1 : t; }      // (std::floor, but quick)
    int tara_ = 0;                                           // Tarutaru women have their own faces, starting here
    struct Kept { std::string path; std::shared_ptr<File> f; };
    std::list<Kept> kept_;
public:
    std::string error;
    bool helm = false;                                       // the one drawn last has a hood or a helmet with an open face on: it can be shown empty
    bool open(std::string const& root) {                     // the game's folder; reads its index
        root_ = root; path_.clear();
        for (int r = 1; r < 10; ++r) {
            std::string const n = r == 1 ? "" : std::to_string(r), dir = r == 1 ? root : root + "/ROM" + n;
            Bytes t[2];
            for (int k = 0; k < 2; ++k) if (FILE* h = std::fopen((dir + (k ? "/FTABLE" : "/VTABLE") + n + ".DAT").c_str(), "rb")) {
                unsigned char b[4096]; std::size_t g; while ((g = std::fread(b, 1, sizeof b, h)) > 0) t[k].insert(t[k].end(), b, b + g);
                std::fclose(h);
            }
            if (path_.size() < t[0].size()) path_.resize(t[0].size(), 0);
            for (std::size_t i = 0; i < t[0].size() && i * 2 + 1 < t[1].size(); ++i) if (t[0][i] == r && !path_[i]) {
                path_[i] = static_cast<std::uint32_t>(r) << 16 | t[1][i * 2] | static_cast<std::uint32_t>(t[1][i * 2 + 1]) << 8;
                if (path_[i] == (1u << 16 | 51 << 7 | 55)) tara_ = static_cast<int>(i);
            }
        }
        if (path_.empty()) error = "the game's files weren't found";
        return !path_.empty();
    }
    std::string where(int id) const {
        std::uint32_t const x = id >= 0 && static_cast<std::size_t>(id) < path_.size() ? path_[static_cast<std::size_t>(id)] : 0;
        return x ? "/ROM" + (x >> 16 == 1 ? std::string() : std::to_string(x >> 16)) + "/" + std::to_string((x & 0xFFFF) >> 7) + "/" + std::to_string(x & 127) + ".DAT" : std::string();
    }
    void forget() { kept_.clear(); }
    void overlay(std::string const& dir) { over_ = dir; kept_.clear(); }
    std::string model_path(int m) const { return where(npc(m)); }      // a monster's or NPC's file, from the game's folder: "/ROM/257/71.DAT"
    std::shared_ptr<File> file(int id) {
        std::string const p = where(id);
        if (p.empty()) return nullptr;
        for (auto i = kept_.begin(); i != kept_.end(); ++i) if (i->path == p) { kept_.splice(kept_.begin(), kept_, i); return kept_.front().f; }
        kept_.push_front({p, read_file(at(p))});
        while (kept_.size() > 18) kept_.pop_back();
        return kept_.front().f;
    }
    // where a gear number is in the index, by race (1 to 8; both Tarutaru share one body)
    static int head(int race) { static int const h[8] = {7112, 10288, 13464, 16640, 19816, 19816, 23216, 26392}; return h[race - 1]; }
    static int second(int race) { static int const h[8] = {41199, 42479, 43759, 45039, 46319, 46319, 47599, 48879}; return h[race - 1]; }
    static int shape(int race) { return race < 6 ? race - 1 : race - 2; }
    static int armour(int race, int slot, int m) {           // (the same as the game's own table of them, in FFXiMain.dll)
        int const k = shape(race), her = race == 6 ? 1 : 0;  // Tarutaru women have a few of their own
        if (m >= 608) return m - 608 + 102961 + 320 * k + 64 * slot;
        return m + (m < 256 ? head(race) + slot * 256 : m < 320 ? 63067 + 448 * k + 64 * slot + (m >= 304 ? 8 * her : 0) : m < 576 ? 70927 + 1536 * k + 256 * slot : 98211 + 160 * k + 32 * slot + 16 * her);
    }
    static int in_main(int race, int m) { int const k = shape(race); return m + (m < 512 ? head(race) + 1280 : m < 640 ? 63131 + 448 * k : m < 896 ? 71887 + 1536 * k : 106405 + 300 * k); }
    static int in_sub(int race, int m, bool shield) {
        int const k = shape(race);
        if (shield && m < 256) return m + head(race) + 1792;
        return m + (m < 512 ? second(race) : m < 640 ? 65947 + 128 * k : m < 896 ? 81359 + 256 * k : 104305 + 300 * k);
    }
    // where a monster's or NPC's model number is in the index. Worked out by comparing the index with the names in AltanaViewerPlus
    // and LandSandBoat's monster numbers: four blocks, and the mounts after them aren't reached this way
    static int npc(int m) { return m < 0 || m > 4465 ? -1 : m < 1500 ? 1300 + m : m < 3000 ? 50295 + m : m < 3500 ? 96907 + m : 98239 + m; }
    // what is in a monster's file, read from its list of parts only:
    //   "m idl wlk run ..." a model, and the moves it has      "d 1 9 165 ..." someone made of a race, a face and gear
    //   "e idl ..." the same, but made of light: hardly anything solid to draw (elementals)
    //   "" nothing that can be shown (many numbers are empty, or only hold an effect)
    std::string what(int m) {
        std::string const p = where(npc(m));
        FILE* h = p.empty() ? nullptr : std::fopen(at(p).c_str(), "rb");
        if (!h) return {};
        bool bones = false; long mesh = 0; int light = 0; std::vector<std::string> moves; int worn[9]; bool any = false; for (int& x : worn) x = 0;
        long at = 0; unsigned char b[16];
        for (int n = 0; n < 4000 && std::fseek(h, at, SEEK_SET) == 0 && std::fread(b, 1, 16, h) == 16; ++n) {
            std::uint32_t w; std::memcpy(&w, b + 4, 4); long const size = static_cast<long>(w >> 7 & 0x7ffff) * 16;
            if (size < 16) break;
            unsigned const kind = w & 0x7f;
            if (kind == 0x29 && size > 48) bones = true;
            else if (kind == 0x2a) mesh += size;
            else if (kind == 0x05) ++light;
            else if (kind == 0x2b) { std::string const k(reinterpret_cast<char*>(b), 3); if (std::find(moves.begin(), moves.end(), k) == moves.end()) moves.push_back(k); }
            else if (kind == 0x07 && std::memcmp(b, "init", 4) == 0 && size < 65536) {
                Bytes d(static_cast<std::size_t>(size - 16)); d.resize(std::fread(d.data(), 1, d.size(), h)); View const v {d.data(), d.size()};
                for (std::size_t o = 0; o + 12 <= d.size(); o += 4) {          // "wear this": 0x38D race, 0x38E face, then head to the other hand
                    std::uint32_t const c = v.u32(o);
                    if (c >= 0x38D && c <= 0x395 && v.u32(o + 4) == 0 && v.u32(o + 8) < 4096) { worn[c - 0x38D] = static_cast<int>(v.u32(o + 8)); any = true; o += 8; }
                }
            }
            at += size;
        }
        std::fclose(h);
        std::string s;
        if (bones && (mesh > 1500 || (mesh > 0 && light > 4))) { s = mesh > 1500 ? "m" : "e"; for (std::string const& k : moves) s += " " + k; }
        else if (any && worn[0] >= 1 && worn[0] <= 8) { s = "d"; for (int x : worn) s += " " + std::to_string(x); }
        return s;
    }
    // where a monster's special move is in the index. Worked out by comparing the bones its motions are made for with the monsters'.
    enum { SPECIALS = 2631 };
    static int special(int a) { return a < 1 ? -1 : a < 512 ? 3900 + a : a < 1511 ? 49647 + a : a < 1536 ? -1 : a < 2047 ? 59193 + a : a >= 2048 && a < SPECIALS ? 84743 + a : -1; }
    struct Played { std::string name; int bones; };
    static std::vector<Played> motions(FILE* h, std::vector<std::string>* asked) {
        std::vector<Played> r; long at = 0; unsigned char b[20];
        for (int n = 0; n < 4000 && std::fseek(h, at, SEEK_SET) == 0 && std::fread(b, 1, 20, h) >= 16; ++n) {
            std::uint32_t w; std::memcpy(&w, b + 4, 4); long const size = static_cast<long>(w >> 7 & 0x7ffff) * 16;
            if (size < 16) break;
            unsigned const kind = w & 0x7f;
            if (kind == 0x2b && size > 32) r.push_back({std::string(reinterpret_cast<char*>(b), 3), b[18] | b[19] << 8});
            else if (asked && kind == 0x07 && size > 80 && size < 65536 && std::fseek(h, at + 16, SEEK_SET) == 0) {     // what happens when: 5 plays a motion
                Bytes d(static_cast<std::size_t>(size - 16)); d.resize(std::fread(d.data(), 1, d.size(), h));
                for (std::size_t o = 64; o + 4 <= d.size() && d[o + 1] && (d[o] || o == 64); o += d[o + 1] * 4u)
                    if (d[o] == 5 && o + 12 <= d.size()) asked->push_back(std::string(reinterpret_cast<char*>(d.data() + o + 8), 3));
            }
            at += size;
        }
        return r;
    }
    // does this body have what the move asks of it? 2: every motion, 1: only some, 0: none, or the move has no motion at all, -1: can't tell
    int fits(int m, int a) {
        std::string const p = where(npc(m)), q = where(special(a));
        FILE* h = p.empty() || q.empty() ? nullptr : std::fopen(at(p).c_str(), "rb");
        if (!h) return -1;
        std::vector<Played> const own = motions(h, nullptr); std::fclose(h);
        h = std::fopen(at(q).c_str(), "rb");
        if (!h || own.empty()) { if (h) std::fclose(h); return -1; }
        std::vector<std::string> asked; std::vector<Played> const with = motions(h, &asked); std::fclose(h);
        std::size_t good = 0;
        for (std::string const& k : asked) {
            bool ok = false;
            for (Played const& x : with) if (x.name == k) for (Played const& y : own) ok = ok || x.bones == y.bones;      // brought along: made for as many bones
            for (Played const& y : own) ok = ok || y.name == k;
            good += ok;
        }
        return good == 0 ? 0 : good == asked.size() ? 2 : 1;
    }
    FILE* file_at(std::string const& path) const { return std::fopen(at(path).c_str(), "rb"); }
    // every move's own motions, read a few at a time: name and bones. False once they're all known
    std::vector<std::vector<Motion>> all_;
    bool index(int some) {
        while (some-- > 0 && all_.size() < SPECIALS) {
            all_.emplace_back();
            std::string const q = where(special(static_cast<int>(all_.size()) - 1));
            if (FILE* h = q.empty() ? nullptr : std::fopen(at(q).c_str(), "rb")) { for (Played const& x : motions(h, nullptr)) { Motion m; m.name = x.name; m.frames = x.bones; all_.back().push_back(m); } std::fclose(h); }
        }
        return all_.size() < SPECIALS;
    }
    // the motions in a file, each at one moment. only: just the ones called that
    File pose(std::string const& path, char const* only, float when) const {
        File f; FILE* h = path.empty() ? nullptr : std::fopen(at(path).c_str(), "rb");
        if (!h) return f;
        long at = 0; unsigned char b[16];
        for (int n = 0; n < 4000 && std::fseek(h, at, SEEK_SET) == 0 && std::fread(b, 1, 16, h) == 16; ++n) {
            std::uint32_t w; std::memcpy(&w, b + 4, 4); long const size = static_cast<long>(w >> 7 & 0x7ffff) * 16;
            if (size < 16) break;
            if ((w & 0x7f) == 0x2b && size > 32 && (!only || std::memcmp(b, only, 3) == 0)) {
                Bytes d(static_cast<std::size_t>(size - 16)); d.resize(std::fread(d.data(), 1, d.size(), h));
                read_motion(View {d.data(), d.size()}, std::string(reinterpret_cast<char*>(b), 4), f, when);
            }
            at += size;
        }
        std::fclose(h);
        return f;
    }
    // how big a monster is when it stands, in yalms: {from the feet to the top, how far it reaches to the sides}. False: nothing to measure
    bool measure(int m, float& tall, float& reach) {
        Look l; l.model = m; l.w = l.h = 16;
        Bytes p; fit_of_ = -2;
        if (!draw(l, p) || fit_of_ != m) return false;
        tall = fit_h_; reach = fit_r_; return true;
    }
    // what a move makes the body do, in order: {start, length (seconds), motion}. From the "main" list, and the lists it starts
    struct Step { float from, length; std::string name; };
    std::vector<Step> steps(int m, int play) const {
        std::string const p = where(play > 0 ? special(play) : npc(m));
        std::vector<Step> r; std::vector<std::pair<std::string, Bytes>> lists;
        FILE* h = p.empty() ? nullptr : std::fopen(at(p).c_str(), "rb");
        if (!h) return r;
        long at = 0; unsigned char b[16];
        for (int n = 0; n < 4000 && std::fseek(h, at, SEEK_SET) == 0 && std::fread(b, 1, 16, h) == 16; ++n) {
            std::uint32_t w; std::memcpy(&w, b + 4, 4); long const size = static_cast<long>(w >> 7 & 0x7ffff) * 16;
            if (size < 16) break;
            if ((w & 0x7f) == 7 && size > 80 && size < 65536) { Bytes d(static_cast<std::size_t>(size - 16)); d.resize(std::fread(d.data(), 1, d.size(), h)); lists.emplace_back(std::string(reinterpret_cast<char*>(b), 4), std::move(d)); }
            at += size;
        }
        std::fclose(h);
        std::function<void(std::string const&, int, int)> const run = [&](std::string const& name, int start, int deep) {
            for (auto const& l : lists) if (l.first == name) {
                Bytes const& d = l.second; int now = start;
                for (std::size_t o = 64; o + 4 <= d.size() && d[o + 1] && (d[o] || o == 64); o += d[o + 1] * 4u) {
                    if (o + 12 > d.size()) continue;
                    View const v {d.data(), d.size()};
                    std::string const k(reinterpret_cast<char const*>(d.data() + o + 8), d[o + 1] > 2 ? 4 : 0);
                    if (d[o] == 5) r.push_back({static_cast<float>(now) / 60, static_cast<float>(v.u16(o + 6)) / 60, k.substr(0, 3)});
                    else if ((d[o] == 3 || d[o] == 0x3b) && deep < 3 && k != name) run(k, now, deep + 1);
                    now += d[o] == 1 ? 0 : v.u16(o + 4);      // (how long until the next one: the wait comes after)
                }
                return;
            }
        };
        run(play > 0 ? "main" : "ati" + std::to_string(-1 - play), 0, 0);
        if (r.empty() && play > 0) {                          // some moves start from another list (ft00, ft10 ...), not from "main": the one that takes longest
            std::vector<Step> best; float most = 0;
            for (auto const& l : lists) {
                r.clear(); run(l.first, 0, 0);
                float end = 0; for (Step const& k : r) end = std::max(end, k.from + k.length);
                if (end > most) { most = end; best = r; }
            }
            r = best;
        }
        std::sort(r.begin(), r.end(), [](Step const& a, Step const& b) { return a.from < b.from; });
        return r;
    }
    // how far apart two poses are: degrees, averaged over the bones (999: not the same bones)
    static float apart(Motion const& a, Motion const& b) {
        double sum = 0; int n = 0; std::size_t j = 0;
        for (Track const& x : a.tracks) {
            while (j < b.tracks.size() && b.tracks[j].bone < x.bone) ++j;
            if (j >= b.tracks.size()) break;
            if (b.tracks[j].bone != x.bone) continue;
            float const* p = x.base; float const* q = b.tracks[j].base;
            double const d = std::fabs(p[0] * q[0] + p[1] * q[1] + p[2] * q[2] + p[3] * q[3]);
            sum += 2 * std::acos(d > 1 ? 1 : d) * 57.2958; ++n;
        }
        return n < 3 ? 999.0f : static_cast<float>(sum / n);
    }
    // the moves that were made for this very body: their motions have its bones, and start or end the way it stands
    std::string find(int m, float most = 14) {
        std::string const p = where(npc(m)); std::string out;
        FILE* h = p.empty() ? nullptr : std::fopen(at(p).c_str(), "rb");
        if (!h) return out;
        std::vector<Played> const own = motions(h, nullptr); std::fclose(h);
        File stand = pose(p, "btl", 0); { File q = pose(p, "idl", 0); for (Motion& x : q.motions) stand.motions.push_back(std::move(x)); }
        for (std::size_t a = 1; a < all_.size(); ++a) {
            bool may = false;
            for (Motion const& x : all_[a]) for (Played const& y : own) may = may || (x.frames == y.bones && y.bones > 8 && x.name.compare(0, 2, "at") != 0);
            if (!may) continue;
            std::string const q = where(special(static_cast<int>(a)));
            float best = 999;
            for (float w : {0.0f, 1.0f}) { File const f = pose(q, nullptr, w); for (Motion const& x : f.motions) for (Motion const& y : stand.motions) best = std::fmin(best, apart(x, y)); }
            if (best <= most) { char t[40]; std::snprintf(t, sizeof t, "%s%d:%.1f", out.empty() ? "" : " ", static_cast<int>(a), best); out += t; }
        }
        return out;
    }
    // the picture: w x h, blue green red alpha, top line first
    bool draw(Look const& l, Bytes& out) {
        error.clear();
        bool const beast = l.model >= 0;
        auto const own = beast ? file(npc(l.model)) : nullptr;
        if (beast && (!own || own->bones.empty() || own->meshes.empty())) { error = "there's no model with that number"; return false; }
        if (l.race < 1 || l.race > 8) { error = "not a race I know"; return false; }
        auto const bones = beast ? own : file(head(l.race) - 40);
        if (!bones || bones->bones.empty()) { error = "the race's files weren't found"; return false; }
        struct Part { std::shared_ptr<File> f; bool face; };
        std::vector<Part> parts;
        bool const both = l.main > 0 && l.sub > 0 && l.sub_kind != 99;
        if (beast) parts.push_back({own, false});
        else {
        parts.push_back({file((l.race == 6 && tara_ ? tara_ : head(l.race) - 32) + l.face), true});
        for (int s = 0; s < 5; ++s) {
            auto f = file(armour(l.race, s, l.piece[s]));
            if (!f) f = file(armour(l.race, s, 0));          // (no such piece: bare)
            parts.push_back({f, false});
        }
        if (l.main > 0) parts.push_back({file(in_main(l.race, l.main)), false});
        if (l.main_kind == 1 && l.main > 0) parts.push_back({file(in_sub(l.race, l.main, false)), false});
        else if (l.sub > 0) parts.push_back({file(in_sub(l.race, l.sub, l.sub_kind == 99)), false});
        if (l.ranged > 0) parts.push_back({file(head(l.race) + 2304 + l.ranged), false});
        }
        bool const fight = l.fight && (beast || l.main > 0 || l.sub > 0);
        int stance = 0;
        switch (l.main_kind) { case 1: stance = 4; break; case 4: case 10: stance = 2; break; case 6: case 7: case 8: case 12: stance = 5; break; default: break; }
        std::shared_ptr<File> played; char now[4] = "";
        if (beast && l.play) {                               // what it does at that moment of the move
            if (fit_of_ != l.model) { Look q = l; q.play = 0; q.tilt = 0; q.turn = 0; Bytes no; if (!draw(q, no)) return false; fit_of_ = l.model; }
            std::string const from = where(l.play > 0 ? special(l.play) : npc(l.model));
            for (Step const& k : steps(l.model, l.play)) {
                if (l.when < k.from || l.when >= k.from + k.length) continue;
                float const t = k.length > 0 ? (l.when - k.from) / k.length : 0;
                File f = pose(from, k.name.c_str(), t);
                if (f.motions.empty() && l.play > 0) f = pose(where(npc(l.model)), k.name.c_str(), t);
                if (!f.motions.empty()) { played = std::make_shared<File>(std::move(f)); std::memcpy(now, k.name.c_str(), 4); }
            }
        }
        auto const moves = played ? played : beast ? own : file(!fight ? head(l.race) - 39 : both && l.main_kind != 1 ? second(l.race) - 384 : head(l.race) + 2560 + stance);

        // the pose
        std::vector<Bone> const& bs = bones->bones;
        std::vector<float> M(bs.size() * 12);
        std::vector<Track const*> tr(bs.size(), nullptr);
        // a move comes in up to three layers (idl0, idl1, idl2); a higher number is another mood, e.g. idl5 for a chest that opened
        char const* pose = fight ? "btl" : "idl"; bool layered = false;
        if (played) pose = now;
        else if (moves && beast) {
            auto has = [&](char const* k) { for (Motion const& m : moves->motions) if (m.name.compare(0, 3, k) == 0) return true; return false; };
            if (!has(pose)) pose = fight ? "idl" : "btl";
            for (Motion const& m : moves->motions) if (m.name.size() == 4 && m.name.compare(0, 3, pose) == 0 && m.name[3] <= '2') layered = true;
        }
        if (moves) for (Motion const& m : moves->motions) if (m.name.compare(0, 3, pose) == 0 && (!layered || (m.name.size() == 4 && m.name[3] <= '2')))
            for (Track const& t : m.tracks) if (t.bone >= 0 && t.bone < static_cast<int>(bs.size())) tr[static_cast<std::size_t>(t.bone)] = &t;
        for (std::size_t i = 0; i < bs.size(); ++i) {
            float q[4] = {bs[i].q[0], bs[i].q[1], bs[i].q[2], bs[i].q[3]}, t[3] = {bs[i].t[0], bs[i].t[1], bs[i].t[2]}, s[3] = {1, 1, 1};
            if (Track const* k = tr[i]) {
                float const* a = k->base; float const b[4] = {q[0], q[1], q[2], q[3]};
                q[0] = a[3] * b[0] + a[0] * b[3] + a[1] * b[2] - a[2] * b[1]; q[1] = a[3] * b[1] - a[0] * b[2] + a[1] * b[3] + a[2] * b[0];
                q[2] = a[3] * b[2] + a[0] * b[1] - a[1] * b[0] + a[2] * b[3]; q[3] = a[3] * b[3] - a[0] * b[0] - a[1] * b[1] - a[2] * b[2];
                for (int j = 0; j < 3; ++j) { t[j] += a[4 + j]; s[j] = a[7 + j]; }
            }
            float n = std::sqrt(q[0] * q[0] + q[1] * q[1] + q[2] * q[2] + q[3] * q[3]); if (n < 1e-9f) n = 1;
            float const x = q[0] / n, y = q[1] / n, z = q[2] / n, w = q[3] / n;
            float const R[12] = {(1 - 2 * (y * y + z * z)) * s[0], 2 * (x * y - z * w) * s[1], 2 * (x * z + y * w) * s[2], t[0],
                2 * (x * y + z * w) * s[0], (1 - 2 * (x * x + z * z)) * s[1], 2 * (y * z - x * w) * s[2], t[1],
                2 * (x * z - y * w) * s[0], 2 * (y * z + x * w) * s[1], (1 - 2 * (x * x + y * y)) * s[2], t[2]};
            float* o = &M[i * 12];
            if (i == 0 || bs[i].parent >= static_cast<int>(i)) std::memcpy(o, R, sizeof R);
            else {
                float const* p = &M[static_cast<std::size_t>(bs[i].parent) * 12];
                for (int r = 0; r < 3; ++r) for (int c = 0; c < 4; ++c)
                    o[r * 4 + c] = p[r * 4] * R[c] + p[r * 4 + 1] * R[4 + c] + p[r * 4 + 2] * R[8 + c] + (c == 3 ? p[r * 4 + 3] : 0);
            }
        }
        // what some gear hides of the rest: a hat the hair on top, a hood all of it, a helmet the face, too, long sleeves the wrists,
        // long trousers the shins, big boots wide trousers (the kinds and who hides what: XimTool's notes)
        unsigned hidden = 0; bool empty = false; helm = false;
        if (!beast) for (Part const& p : parts) if (p.f) for (Mesh const& m : p.f->meshes)
            { if (!p.face && (m.cover == 4 || m.cover == 6)) { helm = true; if (l.hollow) empty = true; } switch (m.cover) { case 2: hidden |= 2; break; case 4: hidden |= 14; break; case 5: hidden |= 30; break; case 18: hidden |= 32; break; case 34: hidden |= 128; break; case 50: hidden |= 64; break; default: break; } }

        // skin everything, turn it, and find its edges
        struct Corner { float x, y, z, nx, ny, nz; };
        struct Face { Corner c[3]; float uv[6]; Tex const* tex; };
        std::vector<Face> faces; std::vector<Corner> pts;
        float const a = (fight && !beast ? -0.60f : -0.43f) * 3.14159265f + l.turn, ca = std::cos(a), sa = std::sin(a);
        float lo[2] = {1e9f, 1e9f}, hi[2] = {-1e9f, -1e9f};
        for (Part const& part : parts) {
            if (!part.f || (part.face && empty)) continue;
            for (Mesh const& m : part.f->meshes) for (int half = 0; half < (m.mirror ? 2 : 1); ++half) {
                pts.clear();
                for (Vert const& v : m.verts) {
                    float p[3] {}, n[3] {};
                    for (int h = 0; h < 2; ++h) {
                        if (h && v.w[1] == 0 && v.p[3] == 0 && v.p[4] == 0 && v.p[5] == 0) continue;
                        unsigned k = half ? v.ref[h] >> 7 & 0x7f : v.ref[h] & 0x7f;
                        if (m.flag & 0x80 && k < m.table.size()) k = m.table[k];
                        if (k >= bs.size()) k = 0;
                        float q[3] = {v.p[h * 3], v.p[h * 3 + 1], v.p[h * 3 + 2]}, u[3] = {v.n[h * 3], v.n[h * 3 + 1], v.n[h * 3 + 2]};
                        unsigned const ax = half ? v.ref[h] >> 14 : 0;
                        if (ax) { q[ax - 1] = -q[ax - 1]; u[ax - 1] = -u[ax - 1]; }
                        float const* b = &M[k * 12];
                        for (int r = 0; r < 3; ++r) {
                            p[r] += b[r * 4] * q[0] + b[r * 4 + 1] * q[1] + b[r * 4 + 2] * q[2] + v.w[h] * b[r * 4 + 3];
                            n[r] += b[r * 4] * u[0] + b[r * 4 + 1] * u[1] + b[r * 4 + 2] * u[2];
                        }
                    }
                    pts.push_back({ca * p[0] + sa * p[2], p[1], -sa * p[0] + ca * p[2], ca * n[0] + sa * n[2], n[1], -sa * n[0] + ca * n[2]});
                }
                std::vector<Tex const*> tx;
                for (std::string const& n : m.texs) {
                    Tex const* t = nullptr; auto i = part.f->texs.find(n);
                    if (i != part.f->texs.end()) t = &i->second;
                    else for (Part const& o : parts) if (!t && o.f) { i = o.f->texs.find(n); if (i != o.f->texs.end()) t = &i->second; }
                    tx.push_back(t);
                }
                for (Tri const& t : m.tris) {
                    if (t.kind > 0 && t.kind < 32 && hidden >> t.kind & 1u) continue;
                    Face f; f.tex = t.tex >= 0 && t.tex < static_cast<int>(tx.size()) ? tx[static_cast<std::size_t>(t.tex)] : nullptr;
                    std::memcpy(f.uv, t.uv, sizeof f.uv);
                    bool sane = true;
                    for (int i = 0; i < 3; ++i) { Corner const& q = f.c[i] = pts[static_cast<std::size_t>(t.v[i])]; sane = sane && std::fabs(q.x) < 200 && std::fabs(q.y) < 200 && std::fabs(q.z) < 200; }
                    if (!sane) continue;         // (a damaged file)
                    for (int i = 0; i < 3; ++i) {
                        lo[0] = std::fmin(lo[0], f.c[i].x); hi[0] = std::fmax(hi[0], f.c[i].x); lo[1] = std::fmin(lo[1], f.c[i].y); hi[1] = std::fmax(hi[1], f.c[i].y);
                    }
                    faces.push_back(f);
                }
            }
        }
        if (faces.empty()) { error = "nothing to draw"; return false; }
        // drawn at twice the size, then halved. The feet stay on one line and people keep their height next to each other
        int const W = l.w * 2, H = l.h * 2;
        static float const tall[8] = {1.78f, 1.65f, 2.07f, 1.95f, 0.98f, 1.00f, 1.68f, 2.31f};
        float const wide = hi[0] - lo[0], middle = (lo[0] + hi[0]) / 2;
        if (l.tilt != 0) {                                   // seen from above (the top comes towards you) or from below
            float const ct = std::cos(l.tilt), st = std::sin(l.tilt), my = (lo[1] + hi[1]) / 2;
            float mz0 = 1e9f, mz1 = -1e9f;
            for (Face const& f : faces) for (Corner const& q : f.c) { mz0 = std::fmin(mz0, q.z); mz1 = std::fmax(mz1, q.z); }
            float const mz = (mz0 + mz1) / 2;
            lo[1] = 1e9f; hi[1] = -1e9f;
            for (Face& f : faces) for (Corner& q : f.c) {
                float const y = q.y - my, z = q.z - mz, ny = q.ny, nz = q.nz;
                q.y = my + ct * y + st * z; q.z = mz + ct * z - st * y; q.ny = ct * ny + st * nz; q.nz = ct * nz - st * ny;
                lo[1] = std::fmin(lo[1], q.y); hi[1] = std::fmax(hi[1], q.y);
            }
        }
        if (beast && !l.play) {                              // (how big it is when it stands: a move is drawn at that size, with room to spare)
            fit_h_ = hi[1] - lo[1]; fit_floor_ = hi[1]; fit_r_ = 0;
            for (Face const& f : faces) for (Corner const& q : f.c) fit_r_ = std::fmax(fit_r_, std::sqrt(q.x * q.x + q.z * q.z));
            fit_of_ = l.tilt != 0 ? -1 : l.model;
        }
        // (a monster: as big as fits, whatever its size)
        float const floor_ = beast && l.play ? fit_floor_ : beast ? hi[1] : l.tilt != 0 ? std::fmax(0.06f, hi[1]) : 0.06f;
        float ground = l.glow ? H * 0.935f : H - 8.0f;
        float s = beast ? 1e6f : H * (l.glow ? 0.86f : 0.91f) / tall[l.race - 1];
        s = std::fmin(s, (ground - 10) / std::fmax(floor_ - lo[1], 0.05f)); s = std::fmin(s, (W - 12) / std::fmax(wide, 0.1f));
        if (beast && l.play) s = std::fmin((ground - 10) / std::fmax(fit_h_ * 1.35f, 0.05f), (W - 12) / std::fmax(fit_r_ * 2, 0.1f));
        // in the middle of the picture, when there's room left above it (a wide one is drawn smaller to fit)
        if (beast && l.play) ground = std::fmin(ground, H * 0.5f + fit_h_ * s * 0.62f);
        else if (beast || l.tilt != 0) ground = std::fmin(ground, H * 0.5f + (floor_ - (lo[1] + hi[1]) / 2) * s);
        float const cx = beast && l.play ? 0.0f : fight || beast ? middle : std::fmax(hi[0] - W / (2 * s) + 6 / s, std::fmin(lo[0] + W / (2 * s) - 6 / s, 0.0f));
        // (kept from one picture to the next: asking for this much memory each time took longer than the drawing)
        std::vector<float>& zb = zb_; zb.assign(static_cast<std::size_t>(W * H), -1e9f);
        std::vector<std::uint32_t>& im = im_; if (im.size() != zb.size()) im.resize(zb.size());      // (only read where zb was set)
        float const L[3] = {0.35f, -0.62f, 0.70f};
        // the nearest first: what's behind them needn't be coloured at all
        std::vector<std::pair<float, Face const*>> order; order.reserve(faces.size());
        for (Face const& f : faces) order.push_back({-(f.c[0].z + f.c[1].z + f.c[2].z), &f});
        std::sort(order.begin(), order.end(), [](auto const& a, auto const& b) { return a.first != b.first ? a.first < b.first : a.second < b.second; });
        for (auto const& which : order) {
            Face const& f = *which.second;
            float x[3], y[3];
            for (int i = 0; i < 3; ++i) { x[i] = W / 2.0f + (f.c[i].x - cx) * s; y[i] = ground + (f.c[i].y - floor_) * s; }
            int const x0 = std::max(0, static_cast<int>(std::floor(std::fmin(x[0], std::fmin(x[1], x[2]))))), x1 = std::min(W - 1, static_cast<int>(std::ceil(std::fmax(x[0], std::fmax(x[1], x[2])))));
            int const y0 = std::max(0, static_cast<int>(std::floor(std::fmin(y[0], std::fmin(y[1], y[2]))))), y1 = std::min(H - 1, static_cast<int>(std::ceil(std::fmax(y[0], std::fmax(y[1], y[2])))));
            float const den = (y[1] - y[2]) * (x[0] - x[2]) + (x[2] - x[1]) * (y[0] - y[2]);
            if (std::fabs(den) < 1e-9f) continue;
            float const over = 1 / den, d0 = (y[1] - y[2]) * over, d1 = (y[2] - y[0]) * over, d2 = -d0 - d1;
            for (int py = y0; py <= y1; ++py) {
                float const gy = py + 0.5f - y[2], gx0 = x0 + 0.5f - x[2];
                float const r0 = gx0 * d0 + (x[2] - x[1]) * gy * over, r1 = gx0 * d1 + (x[0] - x[2]) * gy * over, r2 = 1 - r0 - r1;
                // where this line of the picture is inside the triangle
                float from = 0, to = static_cast<float>(x1 - x0);
                auto const edge = [&](float r, float d) {
                    if (d > 1e-12f) from = std::fmax(from, (-1e-4f - r) / d - 1); else if (d < -1e-12f) to = std::fmin(to, (-1e-4f - r) / d + 1); else if (r < -1e-4f) to = -1;
                };
                edge(r0, d0); edge(r1, d1); edge(r2, d2);
                if (!(to >= from)) continue;
                int const first = static_cast<int>(from), last = std::min(x1 - x0, static_cast<int>(to) + 1);
                std::size_t const line = static_cast<std::size_t>(py * W + x0);
                for (int k0 = first; k0 <= last; ++k0) {
                    float const a0 = r0 + d0 * k0, a1 = r1 + d1 * k0, a2 = 1 - a0 - a1;
                    if (a0 < -1e-4f || a1 < -1e-4f || a2 < -1e-4f) continue;
                    float const z = a0 * f.c[0].z + a1 * f.c[1].z + a2 * f.c[2].z;
                    std::size_t const at = line + static_cast<std::size_t>(k0);
                    if (z <= zb[at]) continue;
                    __m128 col = _mm_set_ps(255, 178, 178, 178);
                    if (Tex const* t = f.tex) {
                        float u = a0 * f.uv[0] + a1 * f.uv[2] + a2 * f.uv[4], v = a0 * f.uv[1] + a1 * f.uv[3] + a2 * f.uv[5];
                        u -= lower(u); v -= lower(v); if (!(u >= 0 && u <= 1 && v >= 0 && v <= 1)) u = v = 0;
                        float fx = u * t->w - 0.5f, fy = v * t->h - 0.5f; int const ix = static_cast<int>(lower(fx)), iy = static_cast<int>(lower(fy)); fx -= ix; fy -= iy;
                        int const X0 = ix < 0 ? ix + t->w : ix >= t->w ? ix - t->w : ix, X1 = X0 + 1 >= t->w ? 0 : X0 + 1, Y0 = iy < 0 ? iy + t->h : iy >= t->h ? iy - t->h : iy, Y1 = Y0 + 1 >= t->h ? 0 : Y0 + 1;
                        unsigned char const* q = t->px.data();
                        auto const texel = [&](int X, int Y) {
                            int b; std::memcpy(&b, q + (Y * t->w + X) * 4, 4);
                            __m128i const no = _mm_setzero_si128(); return _mm_cvtepi32_ps(_mm_unpacklo_epi16(_mm_unpacklo_epi8(_mm_cvtsi32_si128(b), no), no));
                        };
                        __m128 const wx = _mm_set1_ps(fx), wy = _mm_set1_ps(fy), t00 = texel(X0, Y0), t10 = texel(X0, Y1);
                        __m128 const up = _mm_add_ps(t00, _mm_mul_ps(_mm_sub_ps(texel(X1, Y0), t00), wx)), dn = _mm_add_ps(t10, _mm_mul_ps(_mm_sub_ps(texel(X1, Y1), t10), wx));
                        col = _mm_add_ps(up, _mm_mul_ps(_mm_sub_ps(dn, up), wy));
                        if (_mm_cvtss_f32(_mm_shuffle_ps(col, col, 0xFF)) < 5) continue;
                    }
                    float const nx = a0 * f.c[0].nx + a1 * f.c[1].nx + a2 * f.c[2].nx, ny = a0 * f.c[0].ny + a1 * f.c[1].ny + a2 * f.c[2].ny, nz = a0 * f.c[0].nz + a1 * f.c[1].nz + a2 * f.c[2].nz;
                    float const len = nx * nx + ny * ny + nz * nz, d = std::fabs(nx * L[0] + ny * L[1] + nz * L[2]) * _mm_cvtss_f32(_mm_rsqrt_ss(_mm_set_ss(len + 1e-12f))), k = 0.95f + 1.05f * d;
                    __m128i const whole = _mm_cvtps_epi32(_mm_mul_ps(col, _mm_set1_ps(k)));
                    std::uint32_t const p = static_cast<std::uint32_t>(_mm_cvtsi128_si32(_mm_packus_epi16(_mm_packs_epi32(whole, whole), whole))) & 0xFFFFFF;
                    im[at] = p; zb[at] = z;
                }
            }
        }
        out.resize(static_cast<std::size_t>(l.w * l.h) * 4);
        // what's behind you: the same for every picture of this size and these colours
        float const back_[5] = {static_cast<float>(l.w), static_cast<float>(l.h), static_cast<float>(l.back), static_cast<float>(l.glow), 1};
        if (l.glow && std::memcmp(back_, behind_of_, sizeof back_) != 0) {
            std::memcpy(behind_of_, back_, sizeof back_); behind_.resize(static_cast<std::size_t>(l.w * l.h) * 3);
            for (int y = 0; y < l.h; ++y) for (int x = 0; x < l.w; ++x) {
                float const u = (x - l.w * 0.5f) / (l.w * 0.62f), v = (y - l.h * 0.46f) / (l.h * 0.56f);
                float g = std::fmax(0.0f, 1 - (u * u + v * v)); g = g * g * 0.42f;
                for (int j = 0; j < 3; ++j) { int const b = static_cast<int>(l.back >> (16 - j * 8) & 255), q = static_cast<int>(l.glow >> (16 - j * 8) & 255); behind_[static_cast<std::size_t>(y * l.w + x) * 3 + j] = b + (q - b) * g; }
            }
        }
        float const gy = (ground - 0.05f * s) / 2, shade = 0.6f * std::fmax(0.0f, 1 - std::fabs(l.tilt) * 2.5f);
        for (int y = 0; y < l.h; ++y) {
            float const ky = (y + 0.5f - gy) / (l.h * 0.026f), kk = ky * ky;
            float const *za = &zb[static_cast<std::size_t>(y * 2 * W)], *zc = za + W; std::uint32_t const *ia = &im[static_cast<std::size_t>(y * 2 * W)], *ic = ia + W;
            unsigned char* o = &out[static_cast<std::size_t>(y * l.w) * 4];
            float const* g = l.glow ? &behind_[static_cast<std::size_t>(y * l.w) * 3] : nullptr;
            for (int x = 0; x < l.w; ++x, o += 4) {
                unsigned n = 0, sum[3] {};
                auto const add = [&](float z, std::uint32_t p) { if (z > -1e8f) { ++n; sum[0] += p & 255; sum[1] += p >> 8 & 255; sum[2] += p >> 16; } };
                add(za[x * 2], ia[x * 2]); add(za[x * 2 + 1], ia[x * 2 + 1]); add(zc[x * 2], ic[x * 2]); add(zc[x * 2 + 1], ic[x * 2 + 1]);
                if (g) {                                     // a soft light behind you, and your shadow on the ground
                    float dark = 1;
                    if (n < 4 && kk < 1) { float const e = (x + 0.5f - (l.w * 0.5f - cx * s / 2)) / (l.w * 0.27f), d = e * e + kk; if (d < 1) dark = 1 - shade * (1 - d); }
                    float const a = dark * static_cast<float>(4 - n) * 0.25f;
                    for (int j = 0; j < 3; ++j) { float const q = g[x * 3 + j] * a + static_cast<float>(sum[j]) * 0.25f; o[2 - j] = static_cast<unsigned char>(q > 255 ? 255 : q); }
                    o[3] = 255;
                } else {
                    for (int j = 0; j < 3; ++j) o[2 - j] = static_cast<unsigned char>(n ? sum[j] / n : 0);
                    o[3] = static_cast<unsigned char>(n * 255 / 4);
                }
            }
        }
        return true;
    }
};

// a PNG, not compressed: it's read once and thrown away
inline bool save(std::string const& path, int w, int h, Bytes const& px) {
    static std::uint32_t table[8][256] {};                  // (eight bytes at a time)
    if (!table[0][1]) {
        for (std::uint32_t i = 0; i < 256; ++i) { std::uint32_t c = i; for (int k = 0; k < 8; ++k) c = c & 1 ? 0xEDB88320u ^ c >> 1 : c >> 1; table[0][i] = c; }
        for (int t = 1; t < 8; ++t) for (int i = 0; i < 256; ++i) table[t][i] = table[0][table[t - 1][i] & 255] ^ table[t - 1][i] >> 8;
    }
    Bytes out = {0x89, 'P', 'N', 'G', 13, 10, 26, 10}, raw, z = {0x78, 0x01};
    auto big = [](Bytes& b, std::uint32_t v) { for (int i = 24; i >= 0; i -= 8) b.push_back(static_cast<unsigned char>(v >> i)); };
    auto chunk = [&](char const* kind, Bytes const& d) {
        big(out, static_cast<std::uint32_t>(d.size())); std::size_t const from = out.size();
        out.insert(out.end(), kind, kind + 4); out.insert(out.end(), d.begin(), d.end());
        std::uint32_t c = 0xFFFFFFFFu; std::size_t i = from;
        for (; i + 8 <= out.size(); i += 8) {
            std::uint32_t p, q; std::memcpy(&p, &out[i], 4); std::memcpy(&q, &out[i + 4], 4); p ^= c;
            c = table[7][p & 255] ^ table[6][p >> 8 & 255] ^ table[5][p >> 16 & 255] ^ table[4][p >> 24] ^ table[3][q & 255] ^ table[2][q >> 8 & 255] ^ table[1][q >> 16 & 255] ^ table[0][q >> 24];
        }
        for (; i < out.size(); ++i) c = table[0][(c ^ out[i]) & 255] ^ c >> 8;
        big(out, ~c);
    };
    Bytes head; big(head, static_cast<std::uint32_t>(w)); big(head, static_cast<std::uint32_t>(h));
    head.push_back(8); head.push_back(6); head.push_back(0); head.push_back(0); head.push_back(0);
    raw.resize(static_cast<std::size_t>(h) * static_cast<std::size_t>(w * 4 + 1));
    for (int y = 0; y < h; ++y) {
        unsigned char* r = &raw[static_cast<std::size_t>(y) * static_cast<std::size_t>(w * 4 + 1)]; *r++ = 0;
        unsigned char const* p = &px[static_cast<std::size_t>(y * w) * 4];
        for (int x = 0; x < w; ++x, p += 4, r += 4) { r[0] = p[2]; r[1] = p[1]; r[2] = p[0]; r[3] = p[3]; }
    }
    z.reserve(raw.size() + 1024); out.reserve(raw.size() + 2048);
    std::uint32_t a = 1, b = 0; for (std::size_t i = 0; i < raw.size();) { std::size_t const to = std::min(raw.size(), i + 5000); for (; i < to; ++i) { a += raw[i]; b += a; } a %= 65521; b %= 65521; }
    for (std::size_t i = 0; i < raw.size();) {
        std::size_t const n = std::min<std::size_t>(65535, raw.size() - i);
        z.push_back(i + n == raw.size()); z.push_back(n & 255); z.push_back(static_cast<unsigned char>(n >> 8)); z.push_back(~n & 255); z.push_back(static_cast<unsigned char>(~n >> 8 & 255));
        z.insert(z.end(), raw.begin() + static_cast<std::ptrdiff_t>(i), raw.begin() + static_cast<std::ptrdiff_t>(i + n)); i += n;
    }
    big(z, b << 16 | a);
    chunk("IHDR", head); chunk("IDAT", z); chunk("IEND", {});
    FILE* f = std::fopen(path.c_str(), "wb");
    if (!f) return false;
    bool const ok = std::fwrite(out.data(), 1, out.size(), f) == out.size();
    return std::fclose(f) == 0 && ok;
}
}
