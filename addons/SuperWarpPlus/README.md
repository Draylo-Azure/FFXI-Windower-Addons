# SuperWarpPlus (//sw)

superwarp with a window, for Windower 4. By Draylo, based on superwarp by Akaden (maps and the smart command by Staticvoid). Everything superwarp does still works the same way: `//sw` at a warp NPC, `//sw jeuno 2`, `//sw all west 1`, and the rest in [README_superwarp.md](README_superwarp.md).

**Install:** unzip `SuperWarpPlus.zip` into `Windower/addons/`, then `//lua load superwarpplus`. If the old superwarp is still in your addons folder, it asks once: `//sw retire` unloads it and renames its folder to superwarpOLD so it can't be loaded by mistake (`//sw retire undo` puts it back, `//sw retire no` stops the question). The first time each character loads it, that character's superwarp settings are copied over from the old folder. It tells you in chat when a newer version is out (`//sw updates off` turns that off).

* **Pick with the mouse:** `//sw menu` opens the destinations of the warp NPC you're standing at, with an icon on each row. Click one to warp. Me / Party / All picks who goes. Places you haven't unlocked (as of your last visit to that menu) are greyed out.
* **Favorites:** right-click a destination in the window, or `//sw fav add home hp port jeuno 2`, then just `//sw home`. `//sw fav add <name>` with nothing after it saves your last warp. `//sw fav list`, `//sw fav del <name>`.
* **`//sw last`** repeats your last warp, **`//sw back`** takes you to the warp point you left from. Put `a` or `p` in front for everyone or your party.
* **Abyssea by name:** at the town Abyssea warp NPCs, `//sw atto`, `//sw grau`, `//sw lt` (or the full names, even misspelled) go straight to that zone's Cavernous Maw.
* **`//sw exit`** leaves the Mog Garden (or a Mog House).
* **The group readout** lists every character: green when they warped, red with the reason when they couldn't (Too Far, Locked, No Cruor...).
* It waits for a cutscene to end before talking to the NPC, and clears a menu lock left by a warp that failed (the same as `//sw reset`).
* `//sw walk on`: walks up to a warp NPC that's a little too far away. `//sw walkpause <command>` sends `<command> on` / `off` around the walk, to pause a follow addon.
* Drag the window and the readout any time, Ctrl + wheel to resize, 31 themes (`//sw theme <name>`, or Theme in the window), click sounds (`//sw sound off`), `//sw demo` for pictures.
* Settings and favorites per character (`data/settings_<Name>.xml`, `data/sw_<Name>.lua`); `//sw sync` (or `//adm sync`) copies them to your other characters.

Commands: `//sw help`, and `//sw help <system>` (hp wp sg un ab ew pw po vw spd mg so od li ca in we ds to) for each warp system.

**What it sends to the server:** the same warp menu requests as superwarp 1.1.5 (Nov 27 2026), and only through superwarp's own steps, which check that the destination is unlocked and that you can pay before anything is sent. The window, favorites, last and back only choose the destination. Fixes on top of superwarp: no Lua error when warping while zoning; settings saved per character from the start; commands matched as whole words; Limbus chest sync messages from other windows are read as data and never run as code; no packets sent while the addon unloads (that could hang Windower at shutdown).

**The helper:** `libs/_TimersMenu3.dll` (source in `src/`, the same one TimersPlus uses) only reads the name of the game menu you have open, so a menu lock isn't mistaken for your spell list. It never writes to the game's memory, and it gives nothing if it can't find its place.

*superwarp: Copyright (c) 2019, Akaden of Asura, BSD 3-Clause (in SuperWarpPlus.lua), with thanks to Ivaar, Thorny, Kenshi, Lili and Staticvoid. SuperWarpPlus additions by Draylo.*
