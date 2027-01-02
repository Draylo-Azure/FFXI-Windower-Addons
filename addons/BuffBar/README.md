# BuffBar

Your buffs and debuffs with bigger, clearer icons, and the time left under each one. Make the ones that matter big (your avatar's Favor, Doom, Amnesia...), keep the rest small, and resize the whole bar with Ctrl + mouse wheel.

![Right-click a buff and pick Show Big](../../previews/buffbar_show_big.gif)

## Before you start

**The game's own icons and times go away by themselves.** BuffBar hides them while it's loaded, so there's nothing to turn off. It shows the time left itself, read from the same data the server sends the game.

**Use TimersPlus alongside BuffBar.** BuffBar is your status icons, made bigger and easier to read. [TimersPlus](../TimersPlus) does the rest: your recasts, debuffs on your target, party buffs such as songs, rolls and Geo/Indi spells, and shadow counts. The two are made to work together.

## Big and small

- **Right-click any buff > Show Big** (or `//bb big <name>`). It moves to the front at full size. **Show Small**, or the same command again, puts it back.
- **Debuffs too:** make Doom, Amnesia or Paralysis big one at a time the same way, or make **all debuffs big at once** (in Settings, or `//bb big debuffs`). Then a new debuff lands at full size at the front of the bar, where you'll notice it.
- Your avatar's Favor starts big. Every other buff starts small.
- **Ctrl + mouse wheel** over the bar resizes everything (or `//bb size 0.5` to `3`). Small icons are 24 pixels and big ones 44 pixels at size 1.
- `//bb row <n>`: how many small icons go in a row before a new row starts. Big ones stay at the front.

## Long buffs

Buffs with more than 6 hours left (Emporox's Gift, Signet...) show their time as well: `45h`, or days (`5d`) from 100 hours up. To leave those without a time: Settings > Look > **Times On Long Buffs**, or `//bb longtimes`.

## Settings window

**`//bb`** on its own (or **right-click the bar > Settings...**, or `//bb setup`) opens a window with every setting, in four tabs: **Look**, **Borders**, **Order** and **Game**. Click a setting to pick from a list; point at one to read what it does at the bottom. On the Borders tab a **Preview** box beside the window shows your pick, and each option as you point at it in a list. Windows opened from Settings open beside it and close when you change tab. Drag the window anywhere, Ctrl + mouse wheel or dragging its lower right corner resizes it. **Esc** closes it once you've opened or clicked it. Right-clicking a buff only shows what's about that buff; everything else is here.

![Settings window](../../previews/BuffBar_Settings_Borders.png)

## Group borders

Songs, rolls and runes stay side by side with a border round each group. In Settings > Borders (or `//bb border ...`):

- **Look:** Soft Glow, Solid Line, Double Line, Corners Only, Line Underneath, Game Menu Window, Crystal Corners, Brackets, Pillars (sides only), Banner (thick top), Moogle Pom Dots, Rune Ticks, Ground Glow, Halo (wide glow) or No Border.
- **Effect:** Still, Pulse, Slow Breathe, Shimmer, Twin Sparks, Crystal Sparkle, Flicker (Firelight), Wave (Water), Warning Blink, Elemental Cycle, Rainbow, **Moogle Chase** (a moogle runs round the border with a goblin after it, mouths going) or **Moogle Chase (Eats The Dots)** (the same on a line of dots, big ones in the corners: the moogle eats them and they come back once the goblin has gone by).
- **Colour:** Blue Aura, Gold, Purple, Green, each group its own, the bar's theme, Today's Element (follows the Vana'diel day), the eight crystals, Mythril Silver, Gil Gold, Moogle Pom Red, Chocobo Yellow, Tonberry Lantern, Abyssea Aura Teal, or any of the 31 themes' colours.

![Moogle Chase](../../previews/BuffBar_Moogle_Chase.gif)

![Every border effect](../../previews/BuffBar_Border_Effects.gif)

![Border looks](../../previews/BuffBar_Border_Looks.png)
- **Thickness** (thin, medium, thick) and a **tint** behind the icons (off, faint, strong).

## Icons from where you like

Settings > Look > **Icons From** (or `//bb icons buffbar|pack|own`):

- **BuffBar's Own (KenshiDRK):** the icons that come with BuffBar (the default).
- **Your Icon Pack (XIPivot):** every icon from your XIPivot icon packs, in XIPivot's own order. See-through packs like HideStatus are skipped, so HideStatus can stay first in the list.
- **Your Own Folder:** your own pictures in `BuffBar\data\icons\<buff id>.png` (or .bmp). Updates never touch this folder, so you don't have to put your pictures back after every update.

A buff the chosen place doesn't have uses BuffBar's own picture.

## Icon order

By default the small icons go: your everyday buffs, the rolls right after Refresh, then the songs, then the rest, with Aftermath last. Rolls and songs always fit on the top row.

- **Settings > Order** to change where rolls, songs, runes and Aftermath go: First, Right After Refresh, In The Game's Order or Last (songs can also go Right After The Rolls). Keep Rolls And Songs On The Top Row can be turned off there too.
- **Any single buff:** right-click it > **Put It First** or **Put It Last** (Back To Its Usual Place undoes it).
- **Your own order:** Settings > Order > **Arrange Icons Yourself** (or `//bb arrange`) shows every buff you've had as icons. Drag them where you want them, then press **Save**; closing without saving keeps the old order. **Arrange Starts From** sets where the list starts: the game's own order (the buffs on you now, as the game shows them, then the others by number) or the bar's rules. **Arrange Headings** splits it into On You Now and Others You've Had.
- Typed: `//bb order rolls first`, `//bb order songs rolls`, `//bb order aftermath game`, `//bb first <buff>`, `//bb last <buff>`, `//bb unpin <buff>`, `//bb order reset`.

![Arrange window](../../previews/BuffBar_Arrange_Headings.png)

![Debuffs shown big as they land](../../previews/buffbar_debuffs.gif)

![Ctrl + mouse wheel to resize](../../previews/buffbar_resize.gif)

## More

- **Drag** the bar anywhere at any time.
- **Cancel This Buff** in a buff's right-click menu, and **Cancel All Buffs**: it shows what would go first, and can leave Reraise on.
- **Cancel Food**: right-click the Food icon and BuffBar uses one Antacid to take your food off. It finds one in your Inventory, Satchel, Sack or Case, and shows how many you have left. Cancel All Buffs can do it too.
- **In the game's buff menu** the bar drops to the game's own size and spots, so the game's cursor lines up. The icon under the cursor gets a gold frame. In other game windows that open over the icons (items, equipment, every Mog bag, search results, status, key items, quests, missions, linkshell lists, trade, bazaar, shops, delivery, synthesis, help desk, macro editing, friend list, the Auction House) it goes small, hides or stays as it is (your pick). Small leaves it alone if you've moved it away from the game's icons.
- It hides in cutscenes, like the game's own interface.
- **Macro bar:** while you hold Ctrl or Alt (the game's macro bar is up), the bar goes see-through so the macros read through it, or hides, or stays as it is (`//bb macro faded|hide|normal`, or in Settings > Game). It stays whole while the mouse is on it.
- **Avatar Favor pictures:** pick a style for the Favor icons (in Settings, or `//bb styles`).
- **Help for odd names:** some buffs are named differently from what gives them (Hoxne Ampulla gives "Enchantment"). Settings > Look > **Buffs Named Differently** lists them, and `//bb big hoxne` works.
- 31 colour themes (`//bb theme <name>|next|prev`), shared with my other addons and AddonManager's `//adm theme`.
- Settings are saved per character, so several game windows never share a file. `//bb sync` copies one character's setup to your others.
- `//bb demo` and `//bb demo debuffs` show made-up buffs, for placing the bar and taking screenshots.

![Songs, rolls and runes in glowing groups](../../previews/buffbar_groups.png)

## Hiding the game's own icons

BuffBar keeps the game's own small status icons, and their times, off the screen by itself. Nothing to install: no icon pack, no Icon Type setting, no zoning. `//bb gameicons` (or **Game's Own Icons** in the settings) shows them again, and they come back by themselves when BuffBar is unloaded.

A small helper (`libs/_BuffHide1.dll`, source in `src/BuffHide.cpp`) leaves that one window out of what the game draws. Nothing in your game install is changed, and the buff menu and cancelling buffs work as always. After a game update it checks that the game's code is still what it expects; if not, it touches nothing and BuffBar tells you.

**Used the HideStatus pack before?** You don't need it any more: `//pivot r HideStatus`, then zone or restart. It does no harm if it stays.

**If the helper can't work** (right after a game update, say), the pack still does it: copy BuffBar's `XIPivot\HideStatus` folder into `Windower\addons\XIPivot\data\DATs\`, type `//pivot a HideStatus`, set **Menu > Config > Misc > Icon Type** to 2 and zone. It needs [XIPivot](https://github.com/HealsCodes/XIPivot) (by Heals). Full details are in `XIPivot\HideStatus\README.txt`.

## Commands

| Command | |
|---|---|
| `//bb big <buff>` / `//bb small <buff>` | show a buff big or small (name or ID; a typo or two is fine) |
| `//bb cancel all` / `//bb cancel all except <buff>, <buff>` / `//bb cancel <buff>` | cancel every buff the game lets you cancel, all but some, or just one |
| `//bb cancel food` | take your food off with an Antacid |
| `//bb big debuffs` | every debuff big (again: all small) |
| `//bb size <0.5 - 3>` | the size (or Ctrl + mouse wheel) |
| `//bb row <n>` | small icons per row |
| `//bb` / `//bb setup` | the Settings window |
| `//bb icons <buffbar\|pack\|own>` | where the pictures come from |
| `//bb arrange` | the Arrange window: drag the icons into your own order |
| `//bb macro <faded\|hide\|normal>` | the bar while the macro bar is up (`//bb macro debug` logs when it goes up or down) |
| `//bb border <look\|effect\|colour\|thickness\|tint> <value>` | the group borders (e.g. `//bb border effect shimmer`) |
| `//bb order <rolls\|songs\|runes\|aftermath> <first\|refresh\|game\|last>` | where each kind goes (songs can also be `rolls`); `//bb order reset` |
| `//bb first <buff>` / `//bb last <buff>` / `//bb unpin <buff>` | put one buff first or last, or back |
| `//bb times` | the time under each icon on or off |
| `//bb theme <name>\|next\|prev` | colour themes |
| `//bb background` | a theme box behind the icons on or off |
| `//bb groups` | group borders |
| `//bb styles` | the Avatar Favor picture styles |
| `//bb gameicons` | hide or show the game's own icons |
| `//bb covers` | dark covers over the game's timers, if you can't turn them off |
| `//bb snap` / `//bb reset` | back over the game's own icons |
| `//bb pos <x> <y>` | move it by typing |
| `//bb sync` | copy this character's setup to your other characters |
| `//bb demo` / `//bb demo debuffs` | made-up buffs to try it out |

## How it reads things

Your buffs and their times come from the buff list the server sends the game. BuffBar sends nothing to the server, except when you cancel buffs (the same request as cancelling it in the game's menu) or cancel food (moving and using an Antacid).

To line up with the game's buff menu, BuffBar reads which game menu is open with a small library (`libs/_BuffMenu2.dll`). It only reads; its source is in `src/BuffMenu.cpp`. It finds its spot in memory by searching for it when it loads, checks the memory can be read first, and does nothing if it isn't found (for example after a game update).

## Credits

- **Buff icons:** [KenshiDRK](https://github.com/KenshiDRK), made for the community and also used by XivParty. Thank you!
- **XIPivot:** Heals, [github.com/HealsCodes/XIPivot](https://github.com/HealsCodes/XIPivot).
- BuffBar by Draylo.

## Drawn On The Graphics Card

Its window is drawn on the graphics card by Easel, which comes with the addon (`easel.lua` and `libs/v11-easel.dll`). There's nothing to set up, and if it can't start, Windower draws the addon as before.

* `//easel off buffbar` goes back to Windower's drawing, `//easel on buffbar` turns it on again.
* If Windows says `v11-easel.dll` is in use when you unzip an update, choose Skip: it's the same file.

Source: the `easel` branch of github.com/Draylo-Azure/FFXI-Windower-Addons. Its hook in the game's frame is from [nui](https://github.com/jintawk/nui) by jintawk (BSD 3-Clause, see `libs/LICENSE_nui.txt`).
