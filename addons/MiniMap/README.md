# MiniMap (//mmp)

A map of the zone you're in, with everyone on it. Made in the spirit of Windower's FFXIDB minimap, with new code.

**Install:** download both `MiniMap.zip` and `MiniMap_part2.zip` and unzip both into `Windower/addons/`: they fill the same MiniMap folder (GitHub takes no file over 100 MB). Part 2 holds the monsters walking, fighting and falling; without it they stay still. Then `//lua load minimap`. The FFXIDB plugin is unloaded when MiniMap loads, so there's only one map (`//load ffxidb` brings it back). MiniMap tells you in chat when a newer version is out (`//mmp updates off` turns that off).

- **Maps** come from your own game: the sharpest version in your XIPivot map packs, else the game's own map. No map pictures are included.
- **Painted maps (5.39.2, optional):** 331 redrawn maps, a separate download in four zips: [1](https://github.com/Draylo-Azure/FFXI-Windower-Addons/raw/minimap-painted/MiniMap_painted_1.zip) · [2](https://github.com/Draylo-Azure/FFXI-Windower-Addons/raw/minimap-painted/MiniMap_painted_2.zip) · [3](https://github.com/Draylo-Azure/FFXI-Windower-Addons/raw/minimap-painted/MiniMap_painted_3.zip) · [4](https://github.com/Draylo-Azure/FFXI-Windower-Addons/raw/minimap-painted/MiniMap_painted_4.zip). Unzip them into `Windower/addons/` too. Right-click the map > Map Style to pick Painted or Original for this zone, which is remembered, or for every zone (or `//mmp painted here on` / `off`, `//mmp painted on` / `off`). NMs are small pictures where they usually are; point at one for its name and how far around it can spawn. The original maps aren't changed.
- **Dots point the way they face.** You (white arrow), party (blue), alliance (teal), other players (grey), monsters (yellow; red = your party's claim; purple = someone else's), NPCs (green squares), pets (orange diamonds), avatars, ??? and chests.
- **Places:** home points, survival guides, waypoints, portals, maws, auction houses, books and zone exits with where they lead.
- **Moves smoothly:** you stay in the middle and the map glides by under you; everyone on it glides too, instead of hopping. `//mmp pan off` (or Settings, Moves Smoothly) brings the old steps back. It needs Easel, the graphics card drawing that comes with the addon.
- **Always in the middle:** `//mmp mid` keeps you there at the edge of a map too (off to begin with).
- **Circles around you:** up to four, each its own distance and colour: `//mmp range 21 red`, `//mmp range 35 255 80 60`, `//mmp range 21 off`, `//mmp range off`. Or Settings, Icons.
- **Small freezes while a map loads?** `//mmp disk` tells how long your PC takes to save a picture. When that's slow, MiniMap makes them further apart.
- **Floors** switch by themselves. Wide scan results and the monster you're tracking show too.

**Monsters show as themselves:** about 410 looks drawn from the game's own models, with an arrow on the side they're facing. Notorious Monsters
are bigger, and move. They turn the way they face (you see their backs as they walk away), walk when they walk and fight when they fight. When one dies it falls, and lies there until its body is gone. Any that are attacking you or your party pulse red (`//mmp pulse` turns that off). `//mmp moving` keeps ordinary monsters still. Prefer simpler icons? Right-click the map and pick Change Icons, or use your own picture (`data/icons/aggro.png` and so on).

**The big map has a list** underneath: every kind of monster on the map, moving, with its name and IDs. Point at one to ring it on the map,
right-click it to track it. `//mmp legend` turns the list on or off.

**Loot:** each monster in that list shows what it may drop, with the items' own pictures. Point at one for the whole list, with how likely each is and
what can be stolen. Most chances are [LandSandBoat](https://github.com/LandSandBoat/server)'s estimates, before Treasure Hunter. Escha, Reisenjima and
most Adoulin areas come from FFXIclopedia, Gamer Escape, ffxidb.com and the FFXI Legendary Geas Fete guide, often without a chance. Some zones have no loot.
`//mmp loot` turns it on or off. Item pictures are read from your own game files (icon_extractor.lua by Rubenator, BSD licence in the file).

**Avatars, pets, chests and places** (home points, telepoints, survival guides, field manuals, maws, waypoints, moogles) show as their own game models too.
Your own picture in `data/icons` (`Ifrit.png` and so on) comes first. `//mmp icon places game` or `badge` brings the simple ones back. (Spare avatar pictures
in `img/avatars` are from Nalfey's SMN-HUD addon, BSD licence there.)

**Zone banner:** the zone's name over a strip of its scenery. The pictures are from Bryenne's Tourist addon and are read from your copy of it (`addons/tourist`; none are
included here, and it needn't be loaded). Without it the banner is plain. `//mmp banner` turns it off. The character or monster in each picture is in the banner too, from the head down (`//mmp figure`).

**Special NPCs** (Oboro, Monisette, the Gobbie Mystery Box goblins, moogles, Unity and Records of Eminence people and so on) show as themselves; point at one for what
it's for. The list is in `npcs.lua`, and `//mmp special` turns it off.

**Gathering points** show the tool they take: a pickaxe for mining and excavation, a sickle for harvesting, a hatchet for logging (`//mmp gather`).

**Doors, levers and elevators** have small icons of their own (`//mmp doors`). **Shops** show a piece of what they sell, guilds their craft, and there are icons for chocobo stables and delivery boxes (`//mmp shops`). Teleporters, clamming points and the ??? that take an item (with the item, and what it pops) go with the other places (`//mmp places`).

**Your trusts** show as themselves; other people's stay small arrows (`//mmp trusts`).

**Pets shown as monsters:** when DressUpPlus shows a pet, avatar or trust as a monster, the map shows that monster, facing and walking as it does, with the monster's
name when you point at it. Those pictures are drawn from your own game files the first time they're needed (`libs/_MiniLook.dll`, source in `src`) and kept in `data/pics`.

**You and your party in your lockstyles:** right-click the map and pick Show Party In Lockstyle (or `//mmp wear`). Each of you is drawn from
your game files as the game shows you, on a small arrow of your colour, facing your way, and ready to fight when you are. Weapon kinds come
from DressUpPlus's gear list (LandSandBoat's item tables, GPL-3.0), in `kinds.lua`.
On a mount, you're drawn sitting on it as in the game, and a chocobo has its real colour. People fishing or sitting in a chair are drawn that way too.
How big mounts are: Settings, People On Mounts.

**Lines to other zones (5.49):** where you cross to the next zone is a row of small lights, as wide as it really is, read from the zone's own
game file. Fishing spots, more doors, and how far each elevator goes come from there too. `//mmp zonelines` and `//mmp fishspots` turn the first two off.

**Sneak and Invisible (5.43):** two icons beside the small map. A click puts it on you with the best thing you can use right now: Spectral
Jig, the spell, ninjutsu, then Silent Oil, Prism Powder and the like. Point at one to see what it would use. A right-click asks for whom: just
you, or every character you're playing on this PC in the same zone, each on itself. If one of them is a Scholar with Accession (40), Sortie and
Odyssey's Sheol use that for the whole party instead, with the stratagems left shown on a book. Where, who casts, the layout and the look are in
Settings > Sneak + Invisible. `//mmp sneakbtn` turns the icons off. The order comes from the Tiptoes addon (by Lili), which isn't needed.

**Another map of the same zone (5.42):** with [<] and [>] on the big map, or by clicking a small up-and-down sign where the ground goes on
into the zone's next map. The signs are worked out from the walking maps the first time you open the big map in a zone (a second or three).
On another map you still see who's there, NMs and ??? spots, and double-clicking gives the way there. [o] goes back to your own.
`//mmp links` turns the signs on or off.

**NMs where they usually are (5.42, every zone):** a small picture under a silver crown, with how far around it can spawn when you point at
it, and the ??? spots. From LandSandBoat's lists (`nmspots.lua`). Not on Map Pack's maps, which have them written on.

**Which version of the maps (5.42):** Settings > Shape And Look > Maps In Every Zone, or Maps In This Zone (remembered). Map Pack has NMs,
chests and hunting areas written on it, Remapster is sharper. The big map's [map] button goes through them.

**Abyssea NMs:** in every Abyssea zone, each NM shows as a small picture where it usually is (from the spawn list), under a small silver crown;
point at one for its name and a circle of how far around it can spawn (5.36). When the real one is in sight (or one of your windows has seen it), it takes over. `//mmp nmspots` turns them on or off.

**Sortie (5.40).** The whole of Outer Ra'Kaznar [U] at once, both floors, in place of the game's little pieces: every sector in its own colour, the gates and which key
opens them, the basement gates that never open (Dead End; routes keep away from them), the ground floor's Bitzers and a small picture of what lives in each room (point at it for how many).
- `//mmp sortie both|floor|game`: both floors, the whole floor you're on, or the game's own pieces. Also: right-click the map > Sortie Map.
- `//mmp sortie colours`: the sector colours on or off. `//mmp rooms`: what's in each room, on or off.
- It doesn't track anything: it's a drawn map, and asks the game for nothing. Drawn from LandSandBoat's navmesh; Sortie's gates, keys and rooms from players' maps (Remapster, Cerberus.Kylos on FFXIAH, bg-wiki.com).

**Quests and missions (5.33).** The game's own !! marks the NPCs with something for you: green for a quest you can start, blue for a part in one you're on, red for a part in your mission. Point at one for its name, what to bring and the reward. It fills in the first time you change areas. `//mmp quests` and `//mmp missions` turn them on or off (also in the right-click menu), `//mmp quests start` shows only the ones you can start, `//mmp quests size 150` makes them bigger. Quest and mission data from LandSandBoat; not every quest is in it. Right-click a !! for Route To (5.39).

**Key items (5.30).** A line under the map in two towns (right-click the map > Turn Off Key Item Line):
- **Mhaura:** your Ambuscade primers, Vol. 1 and Vol. 2. One you have is an open book with its pages turning, one you don't is closed and dim. Only want one? Right-click a book, or `//mmp primers 1|2|both`.
- **Rabao:** when you can get your next Moglophone. It learns the time when you get one, or when you ask at the ???.

**Too many of one kind (5.26.5, off unless you turn it on: right-click > Turn On Hide Buttons):** where there are lots of one thing about (chests in Abyssea, a crowd of the same monster), a small button for it
shows in a column on the map's left side, with how many. Click it to hide that kind (the button stays, crossed out; click again to bring them back).
Your target and monsters you're fighting always show. Right-click, Show Every Kind Again, brings them all back.

**Clearer paths:** on Abyssea - Attohwa's map, everywhere you can't walk is darkened, with a dark edge along the ground you can, so the paths
through the hills stand out. Right-click, Plain Map (or `//mmp paths`) turns it off. Made from the same walking maps as the routes (`walk`, see `src/walkmask.py`).

**The way there:** open the big map and double-click a spot: a gold dotted line shows the shortest walk from you to a flag there, round walls and
buildings, up and down stairs, and it follows you as you go, on the small map too. Right-click someone for Route To, or anywhere on the big map for
Route Here. Double-click the flag (or `//mmp route clear`) to drop it; it goes by itself when you get there. In Abyssea, Escha/Reisenjima and Adoulin's zones the route takes a conflux, portal or waypoint when that's quicker (both ends
show a swirl; it uses the one you'd take with SuperWarp, //sw ab 7 and so on). Where the way goes on to another floor's
map, a gold diamond marks the spot. It doesn't know about gates you need a key for, or Home Points and other warps. The ground of each zone, in
`nav`, is made from [LandSandBoat](https://github.com/LandSandBoat/xiNavmeshes)'s navmeshes (GPL-2.0); `libs/_MiniPath.dll` (source in `src`) finds the walk.

**Looking at other zones (5.47):** on the big map, click a zone exit to see the map it leads to, and go on from there. My Map (or Esc) goes back to your own.

**Pins (5.47):** right-click the map, Add A Pin Here, or `//mmp pin <name>`. Right-click a pin to change its name, symbol or colour. Your other characters on this PC get the same pins (Settings, More turns that off).

**Compass bar (5.47, off to begin with):** `//mmp bar` puts a bar along the top of the screen with who is in front of you and to your sides. Drag it anywhere, Ctrl + scroll resizes it. What it shows is in Settings, More.

**Gates, lifts and ships (5.47):** gates near you show open or shut, lifts show going up or down, and ships and airships show at the dock. It reads them from the game's memory and sends nothing. `//mmp moves` turns it off, `//mmp gates` says what it can read.

**Remapster's 2027 maps (5.47):** unzip the pack into `XIPivot/data/DATs` so there's a `remapster-maps` folder and MiniMap uses it by itself. Those maps have home points, guides and so on printed on them: MiniMap shows its own moving ones right there instead, and covers the printed ones in its picture with your map's own paper (5.48; your map files aren't changed). `//mmp printed` shows the printed ones. Settings, Shape And Look picks another version.

**Mount button (5.48):** right of the zoom button under the small map. Click it to get on or off, right-click it to pick a mount, a random one each time, or to have your other characters in the zone get on with you. With RandomMountPlus installed it opens that too. `//mmp mountbtn` turns it off.

**Sharper (5.47):** with Windower's UI scaled up, the map is now cut for your real screen size. Slow PC? `//mmp crisp` turns it off. Crystals and books are smaller, and `//mmp placesize 50` to `200` sets their size.

**Find a monster:** `//mmp find <name>` (part of it will do) or right-click, Find a Monster. It shows where each one is, where it was last seen, or its usual spot, and which way the nearest is. `//mmp find` alone stops.

**Last seen:** NMs wear a gold crown. Where you last saw one it stays on the map as itself under a silver crown, lying down if it died there; point at it for when (`//mmp seen`, and `//mmp nms` for a list). Nothing is sent to the game for any of this.

**Size:** Shift + scroll over the map makes the models bigger or smaller, separately for the small and the big map. Or `//mmp models 150`, or right-click, Model Size.

**Settings window (5.41):** right-click the map and pick Settings, or `//mmp settings`. Shape, colour theme, size, layout, what shows on the map, icons and events, all in one window. Drag it anywhere, Ctrl + scroll to resize it.

**The right-click menu is short now:** only what you'd do on the spot (Settings, Wide Scan Now, Find a Monster, and Track or Route To on whatever you clicked). Every on/off and choice this page says is in the right-click menu is in the settings window. Want the long menu back? Settings, Layout, turn off Short Right-Click Menu.

**Shapes:** 18 of them: square, rounded, soft, circle, octagon, bevel, hexagon, diamond, gem, crystal, shield, arch, plaque, stepped, scallop, wide, tall and temple (`//mmp shape shield`, or pick one in the settings window).

**Layouts (5.41):** seven to pick from: the zone's banner on top, under the map or gone, and where you are at the bottom, at the top, or only while the mouse is on the map. The border can have its own colour, and the small map can be see-through.

**Maps the game doesn't have (5.22, 5.23):**
- **Temenos and Apollyon (5.26):** every floor of both, drawn from the game's own walkable ground (LandSandBoat's navmeshes), so every edge, gap and hole is where it really is, and you, your party and the monsters always stand on the map. The map switches to the floor you're on by itself, and its name shows in the title (Temenos - North Tower F2). All seven floors of each Temenos tower, the Central Tower with its basement, and both Apollyon entrances are included.
- **58 more zones (5.28, 5.29):** every zone that had no map at all (Talacca Cove, Walk of Echoes and the like) gets one, drawn the same way from the game's walkable ground, a picture per floor. Shallow water you can wade through is blue, paths that lead nowhere get a red Dead End sign (hidden near exits and entrances), and the way into a battlefield (Burning Circle, Shimmering Circle, Protocrystals...) shows as crossed swords, in every zone.
- **Sheol A, B and C (5.29.2):** every floor of all three, cut from the same walkable ground by where each floor lies (the floor positions recorded by ffxicreator's Minimaps addon), with the floor's name in the title.
- **Fixed in 5.39.3:** the medium maps of these zones were drawn at twice their size, so you stood beside the ground (Sheol C Floor 2, for example), and the small ones didn't show at all. All 143 are redrawn, larger and sharper, and line up with where you stand.
- **Mog Garden:** MiniMap draws it from the ground you walk on, and from where the furrows, veins, moogles and monsters stand. It starts with the garden's main round and fills in as you go about it. Each character keeps its own notes in `data/ground_280_<name>.txt`, and every window draws from all of them.
- The Green Thumb Moogle shows as a moogle. A special NPC the zone has only one of (a Porter Moogle) moves to where the game puts it as soon as it's loaded.

**Fit This Map (5.25):** the Limbus maps no longer need it, but it's still there: if a Temenos or Apollyon floor ever sits a little off, open the big map, right-click, Fit This Map. A box comes out beside the map with how to do it: drag on the map to move everyone (you, NPCs, the others) onto where they really stand, Ctrl + scroll to spread them out or bring them closer, then Done (or Cancel, or Put Back for the floor as it came). Each character keeps its own file (`data/fit_<name>.txt`), every window uses the newest fit of each floor. The floor shown also follows the name the game gives it in its Limbus display (NW_Floor_#2 and so on).

**Edge markers (5.27):** zoomed in, warps, Home Points, Survival Guides, battlefield entrances and, in Limbus, the ???, the way out and the way up show as an arrow on the map's edge pointing at them, with how far. Click one for a route there. Right-click the map: Turn Off Edge Markers. In Temenos the teleport where you come in is marked Entrance, and the Matter Diffusion Module that takes you up a floor shows as a swirl, Portal Up (5.29.1).

**Copying settings to your other characters:** `//mmp sync` copies position, size, zoom (also each zone's own) and options. Characters in another zone switch to that zone's zoom at once (5.39).

**Zoom Per Zone (5.24, on by default from 5.26.6):** the magnifier just right of the plate under the small map. Off (grey): one zoom for every zone. On (gold): each zone keeps the zoom you last set there and puts it back when you come in again. Hover it for what it's set to; it's kept per character and copied by `//mmp sync`.

Drag to move, scroll to zoom, Ctrl + scroll to resize, right-drag to look around, double-click for the big map.
Commands are listed at the top of MiniMap.lua.

Right-click a monster or NPC on the map to track it with wide scan.

It only shows things, apart from that menu: Track and Wide scan ask the game for what its own Wide Scan menu does, when you click them. Settings are kept per character, and it is multibox safe.

Ships, and how gates, lifts and ships are found in the game, come from [Remapster](https://github.com/Remapster) by Akaden and Spalose (Apache License 2.0, see `libs/NOTICE_Remapster.txt`), changed for MiniMap; the source is `libs/minimove.cpp`.

Thanks: place positions and which monsters are aggressive from [LandSandBoat](https://github.com/LandSandBoat/server); how map spots, map files and the
grid work was checked against the notes in [ffxidb-minimap-patches](https://github.com/delphyne/ffxidb-minimap-patches).

**Abyssea time left (5.13):** the visitant time under the map stays a calm, steady blue while you have over 10 minutes,
warms to amber from 10 minutes, and only turns into the flickering red flame for the last five minutes.

**Abyssea timer (5.15):** centred under the map, in one of four styles (right-click the map > Abyssea Timer, or
`//mmp abystyle duo|plate|stone|plain`): **Duo** (default) has the zone's boss on the left and its Caturae / Iron Giants on the
right, changing every 8 seconds; **Plate** puts the time on a plate in the zone's colour with the boss; **Stone** shows a small
traverser stone; **Plain** is just the time. `//mmp demo` shows the zone you're in (or each Abyssea zone in turn elsewhere).
`//mmp abycheck` shows the time from the game's lines and from the Visitant buff.

## Drawn On The Graphics Card

Its window is drawn on the graphics card by Easel, which comes with the addon (`easel.lua` and `libs/v11-easel.dll`). There's nothing to set up, and if it can't start, Windower draws the addon as before.

* `//easel off minimap` goes back to Windower's drawing, `//easel on minimap` turns it on again.
* If Windows says `v11-easel.dll` is in use when you unzip an update, choose Skip: it's the same file.

Source: the `easel` branch of github.com/Draylo-Azure/FFXI-Windower-Addons. Its hook in the game's frame is from [nui](https://github.com/jintawk/nui) by jintawk (BSD 3-Clause, see `libs/LICENSE_nui.txt`).
