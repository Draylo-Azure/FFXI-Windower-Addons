// what //dup scan writes. A line for each move ("a number size") and each monster ("m number what"), then its motions:
// " name bones frames" and the turns of the bones in its first (and, for moves, last) moment; "?" lists the motions a move asks for
struct Scan {
    lookdraw::Drawer d; std::FILE* out = nullptr; int at = 1, part = 0;
    enum { MODELS = 4466 };
    Scan() = default; Scan(Scan const&) = delete; Scan& operator=(Scan const&) = delete;
    ~Scan() { if (out) std::fclose(out); }
    std::string start(char const* folder, char const* file) {
        if (!d.open(folder)) return d.error;
        out = std::fopen(file, "wb");
        return out ? "" : "the file can't be written";
    }
    int percent() const { return part == 0 ? at * 60 / lookdraw::Drawer::SPECIALS : 60 + at * 40 / MODELS; }
    void turns(lookdraw::Motion const& m) {
        std::fputs(" :", out);
        for (auto const& t : m.tracks) {
            std::fprintf(out, "%02x", t.bone & 0xff);
            for (int k = 0; k < 4; ++k) { int v = static_cast<int>(t.base[k] * 127 + (t.base[k] < 0 ? -0.5f : 0.5f)); std::fprintf(out, "%02x", (v < -127 ? -127 : v > 127 ? 127 : v) & 0xff); }
        }
    }
    bool one() {                                  // false: that was all
        if (part == 0) { if (at >= lookdraw::Drawer::SPECIALS) { part = 1; at = 0; } else { move(at++); return true; } }
        if (at >= MODELS) { std::fputs("end\n", out); return false; }
        model(at++);
        return true;
    }
    void move(int a) {
        std::string const p = d.where(lookdraw::Drawer::special(a));
        std::FILE* h = p.empty() ? nullptr : d.file_at(p);
        if (!h) return;
        std::vector<std::string> asked; auto const with = lookdraw::Drawer::motions(h, &asked); std::fclose(h);
        std::fprintf(out, "a %d ?", a);
        for (auto const& k : asked) std::fprintf(out, " %s", k.c_str());
        std::fputc('\n', out);
        if (!with.empty()) both(p, with, nullptr, true);
    }
    void model(int m) {
        std::string const s = d.what(m);
        if (s.empty()) return;
        std::fprintf(out, "m %d %s\n", m, s.c_str());
        if (s[0] == 'd') return;
        std::string const p = d.where(lookdraw::Drawer::npc(m));
        std::FILE* h = d.file_at(p);
        if (!h) return;
        auto const own = lookdraw::Drawer::motions(h, nullptr); std::fclose(h);
        std::fputs(" #", out); for (auto const& x : own) std::fprintf(out, " %s%d", x.name.c_str(), x.bones); std::fputc('\n', out);
        both(p, own, "btl", false); both(p, own, "idl", false);
    }
    void both(std::string const& p, std::vector<lookdraw::Drawer::Played> const& with, char const* only, bool end) {
        lookdraw::File const a = d.pose(p, only, 0); lookdraw::File b; if (end) b = d.pose(p, only, 1);
        for (std::size_t i = 0; i < a.motions.size(); ++i) {
            auto const& m = a.motions[i]; int bones = 0;
            for (auto const& x : with) if (m.name.compare(0, 3, x.name) == 0) bones = x.bones;
            std::fprintf(out, " %s %d %d", m.name.c_str(), bones, m.frames);
            turns(m); if (i < b.motions.size()) turns(b.motions[i]);
            std::fputc('\n', out);
        }
    }
};
