// The few bytes put where the game asks a character's name before drawing it over its head (shared with DressUpPlus's _DressName.dll)
#pragma once
#include <cstddef>
#include <cstdint>
#include <cstring>
#include <initializer_list>
constexpr unsigned char kBefore[] = {0x8B, 0x16, 0x8B, 0xCE}, kCall[] = {0xFF, 0x92, 0xCC, 0x00, 0x00, 0x00}, kAfter[] = {0x50, 0x8D, 0x44, 0x24, 0x24, 0x68};
constexpr char kMark[] = "DressUpPlus names 1";
constexpr std::uint32_t kNobody = 0xFFFFFFFF;
constexpr int kMost = 24, kBlank = 200;
struct Name { std::uint32_t id; char text[60]; };
struct Page { char mark[32]; Name names[kMost + 1]; unsigned char code[128]; };       // the very layout DressUpPlus uses: either one can make it, both use it
struct Mine { char mark[16]; std::uint32_t none; std::uint32_t ids[kBlank + 1]; std::uint32_t seen[kBlank + 1]; };    // none: an empty name; ids: who has it (the last is nobody); seen: the game was about to draw that one's name
static_assert(offsetof(Mine, seen) - offsetof(Mine, ids) == (kBlank + 1) * 4, "seen");
static_assert(sizeof(Name) == 64 && offsetof(Page, code) == 32 + 64 * 25 && sizeof(Page) == 32 + 64 * 25 + 128, "layout");

// at: where the code will be read its names from (addresses as the game sees them). Returns how many bytes
inline std::size_t assemble(unsigned char* out, std::uint32_t names, std::uint32_t ids, std::uint32_t none) {
    unsigned char* c = out;
    unsigned char *outs[4], *blank = nullptr, *next = nullptr, *found = nullptr; int n = 0;
    auto put = [&](std::initializer_list<unsigned char> l) { for (unsigned char b : l) *c++ = b; };
    auto word = [&](std::uint32_t v) { std::memcpy(c, &v, 4); c += 4; };
    auto jump = [&](unsigned char op) { *c++ = op; *c++ = 0; return c; };             // (short; where it goes is filled in later)
    auto here = [&](unsigned char* from) { from[-1] = static_cast<unsigned char>(c - from); };
    auto back = [&](unsigned char* to) { *c++ = 0xEB; *c = static_cast<unsigned char>(to - (c + 1)); ++c; };
    put({0x56, 0x8B, 0xF1});                                 // push esi; mov esi,ecx              the character's body
    put({0xFF, 0x92, 0xCC, 0, 0, 0});                        // call [edx+0xCC]                    eax: its name
    put({0x80, 0x38, 0x00}); outs[n++] = jump(0x74);         // cmp byte [eax],0; je out           (not to be shown anyway)
    put({0x8B, 0x56, 0x70, 0x85, 0xD2}); outs[n++] = jump(0x74);      // mov edx,[esi+0x70]; test edx,edx; je out
    put({0x8B, 0x52, 0x78});                                 // mov edx,[edx+0x78]                 its id
    *c++ = 0xB9; word(ids);                                  // mov ecx,ids
    unsigned char* a = c;
    put({0x83, 0x39, 0xFF}); next = jump(0x74);              // cmp dword [ecx],-1; je next
    put({0x39, 0x11}); blank = jump(0x74);                   // cmp [ecx],edx; je blank
    put({0x83, 0xC1, 0x04}); back(a);                        // add ecx,4; jmp a
    here(next); *c++ = 0xB9; word(names);                    // next: mov ecx,names                 DressUpPlus's, as it does it
    unsigned char* b = c;
    put({0x83, 0x39, 0xFF}); outs[n++] = jump(0x74);         // cmp dword [ecx],-1; je out
    put({0x39, 0x11}); found = jump(0x74);                   // cmp [ecx],edx; je found
    put({0x83, 0xC1, 0x40}); back(b);                        // add ecx,64; jmp b
    here(blank); put({0xC7, 0x81}); word((kBlank + 1) * 4); word(1);     // blank: mov dword [ecx+seen-ids],1
    *c++ = 0xB8; word(none); put({0x5E, 0xC3}); // blank: mov eax,none; pop esi; ret
    here(found); put({0x8D, 0x41, 0x04});                    // found: lea eax,[ecx+4]
    for (int i = 0; i < n; ++i) here(outs[i]);
    put({0x5E, 0xC3});                                       // out: pop esi; ret
    return static_cast<std::size_t>(c - out);
}
