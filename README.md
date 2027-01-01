# Draylo's FFXI Windower Addons

Windower 4 addons for Final Fantasy XI, built for **multiboxing**. Each one works with several game windows open at once: settings are saved per character, and the windows don't clash with each other.

## Install

1. Download the zip from [`downloads/`](downloads).
2. Unzip it into `Windower/addons/`, so you end up with `Windower/addons/<AddonName>/<addonname>.lua`.
3. In game, type `//lua load <addonname>`, or add `lua load <addonname>` to `Windower/scripts/init.txt` to load it every time.

### Need Help?
Message me on Discord: **@Draylo**. Bug reports are also welcome in the Issues tab.

### New versions
**[Latest Updates](LATEST_UPDATES.md)** lists every update of every addon, newest first. If you stopped using one because of a bug, look there: it may be fixed.

When you log in, one short message in chat lists which of these addons have a newer version, also ones in your addons folder that you don't have loaded. Each new version is told once. It only tells you: nothing is downloaded or installed by itself.

- For this it reads one text file, [`updates.txt`](updates.txt), from this page, at most once an hour for all the addons and game windows together. Nothing about you or your characters is sent.
- `//<command> updates` looks now for that addon, for example `//isp updates`. `//<command> updates all` shows what changed in all of them.
- `//<command> updates off` turns it off for that addon, `//<command> updates offall` for all of them. `on` and `onall` turn it back on.

### Drawn On The Graphics Card

These addons (all but Hoxne) are drawn on the graphics card by **Easel**, a small engine that comes inside each one, so there's nothing else to download. It should make them smoother, above all when you drag or scroll a window. If it can't start, Windower draws them as before.

- `//easel off <addon>` goes back to Windower's drawing for one addon, `//easel on <addon>` turns it on again
- If Windows says `v11-easel.dll` is in use when you unzip an update, choose Skip: it's the same file
- The source is on the [`easel` branch](https://github.com/Draylo-Azure/FFXI-Windower-Addons/tree/easel). Its hook in the game's frame is from [nui](https://github.com/jintawk/nui) by jintawk. Thank you!

### Old versions
AddonManager, InvSpacePlus, EquipViewerPlus, SkillchainsPlus, AutoTargetPlus, DressUpPlus, RandomMountPlus and PhantomGemPlus each replace an older addon (plugin_manager, InvSpace, EquipViewer, Skillchains, LimbusTarget, DressUp, RandomMount, PhantomGem). If the old one is still in your addons folder, the new one says so once in chat and asks. `//<command> retire` (for example `//isp retire`) unloads the old addon and renames its folder to `<name>OLD`, so it can't be loaded by mistake next to the new one. Nothing is deleted or changed unless you type it.

- `//<command> retire undo` renames it back, `//<command> retire no` stops the question.
- If the old addon is ticked in the Windower launcher, untick it there too, or the launcher downloads it again.

---

## AddonManager — pick which addons load on which character, in game
![AddonManager](previews/addonmanager.gif)

A rework of Byrth's plugin_manager with an in-game window, so you never have to edit `settings.xml` by hand again. The loading side is still Byrth's: same file, same per-character lists. The first time it runs it copies your lists over from plugin_manager, so nothing has to be set up again.

- **One row per addon** with a short note on what it does and a box for Global and for each character. Click a box and it's saved; with "Load now" on, the addon also loads or unloads on that character straight away, even in another game window.
- **Find things fast:** tabs sort your addons into groups (Combat, Job HUDs, Targeting, Content, Craft/Items, Chat/UI, Misc), there's a search box, and an A–Z row (or just press a letter with the mouse over the window) shows every addon starting with that letter.
- **Recently Added / Recently Adjusted** tabs list addons that are new in your folder, or whose code or settings changed, in the last 30 days.
- **All column:** adds an addon to everyone or removes it from everyone. Solid green means everyone has it, a green ring means some do.
- **Tools:** `[R]` restarts just that addon wherever it's ticked. `[S]` copies that addon's position and size from the character you're on to all your characters. It works out where the addon keeps them (shared `settings.xml`, one file per character, XML or Lua), only touches display settings, and keeps a backup of every file it changes.
- **Characters that aren't logged in get it too:** two characters on one account can never be on together, so `//adm sync all` also writes this character's look and options into the settings files of those that are logged out, ready for their next login. `//adm sync alts` does only those, and `//adm sync from <name>` gives the character you're on that one's look. What is each one's own (learned timers, mounts, gear) stays, and every changed file keeps a backup beside it. A brand-new character has to log in once first.
- **Outside column:** shows addons that also load from the Windower launcher or `init.txt` (those load no matter what the list says), with a button to open `init.txt`.
- **Notes fill themselves in** from Windower's addon descriptions and each addon's readme; double-click a note to write your own.
- **Double-click a character's name** to see only their addons; drag a name to reorder the columns.
- **Safer clicking:** boxes can need a double-click, and a lock button stops any changes while you're busy.
- **Gentler reloads:** reloading AddonManager doesn't restart your addons. `[Reload my addons]` and `[Reload everyone]` do it on purpose.
- **Multibox friendly:** each change re-reads the file and touches only that one entry, so windows never overwrite each other. `[Sync: on]` shares the window's position and size with your other characters.
- Drag the window from anywhere, Ctrl + mouse wheel resizes it, hover any button for help, Esc closes it.

![AddonManager tab](previews/addonmanager_tab.png)

Commands: `//adm` · `find <text>` · `add|remove <addon> [who]` · `load` · `reload` · `reloadall` · `sync <addon>|all|alts|on|off` · `sync from <name>` · `theme <name>` · `all <command>` · `click single|double` · `cat <addon> <tab>` · `desc <addon> <text>` · `demo` · `size <n>` · `resetpos`. The full list is at the top of the lua file. `//pm` still works.

`//adm demo` shows made-up characters and addons, which is what the pictures here show. Use `lua load AddonManager` in `init.txt` in place of plugin_manager. It unloads plugin_manager by itself so the two never run together; once you're happy, switch plugin_manager off in the launcher, and `//adm retire` renames its folder to plugin_managerOLD so it can't be loaded by mistake. **3.0 is new**, so please report anything odd in the Issues tab.

*By Byrth (BSD 3-Clause); 3.0 window by Draylo.* [Download](downloads/AddonManager.zip)

## WyvHUD — Dragoon wyvern HUD
| Normal | With TP bar | Low HP |
|---|---|---|
| ![WyvHUD](previews/wyvhud.png) | ![WyvHUD with TP bar](previews/wyvhud_tp.png) | ![WyvHUD low HP](previews/wyvhud_low.png) |

A big picture of your wyvern with its HP bar (plus an optional TP bar). When HP runs low, the wyvern switches to a resting pose and pulses red with a soft glow, under a "LOW HP!", and a red line in the game leads from you to him. It only shows while you're DRG with a wyvern out.

![WyvHUD's buttons](previews/wyvhud_buttons.png)

**Buttons**, beside the HP, each with its recast: **SW** Steady Wing, **SL** Spirit Link, **HP+** Restoring Breath, **SS** Spirit Surge (it asks "Sure?" and goes on the second click). At low HP a big Spirit Link button comes up over his name (Steady Wing while Spirit Link isn't ready), and clicking his picture uses Spirit Link too. One click is one ability; nothing is used by itself.

The wyvern pictures are included and work straight away. To use your own, replace `images/wyvern.png` and `images/wyvern_low.png` (the resting pose), and delete `images/wyvern_glow.png` (it has the shape of the included one).

- `//wyv test` show it with sample values so you can drag it into place
- `//wyv tp` show or hide the TP bar
- `//wyv size <n>` scale it (1 = default, 1.5 = 50% bigger)
- `//wyv warn <n>` LOW HP warning at or below n% (default 25, 0 = off)
- `//wyv warnlook glow|box` the red glow, or a plain red square
- `//wyv buttons right|under|off` beside the HP, in a row with their names under the HUD, or none
- `//wyv lowbutton on|off` the big button at low HP · `//wyv line on|off` the red line
- `//wyv steady | link | breath | surge` the same as a click, for a macro or key (surge: twice)
- `//wyv color r g b` · `//wyv reset`

*Based on SMN-HUD by Nalfey (BSD 3-Clause). The in-game line uses the TargetLines renderer by MogSafe, bundled (MIT).* [Download](downloads/WyvHUD.zip)

## AvatarHUD — your avatar, moving, with its timers and favorite pacts
![AvatarHUD](previews/avatarhud_panels.png)

A Summoner window in the spirit of WyvHUD, grown a lot bigger. Your avatar moves as your real one does, from the game's own models: standing, fighting, every blood pact, and the long summoning from the cutscenes. Around it: its HP, TP, Rage and Ward timers, and a favorite Rage and Ward you can use with one click.

- **Favorite pacts:** click to use, right-click to pick the pact, who it goes on (your target, the battle target, the party member with the lowest HP...) and whether it goes at once or waits for the timer. Point at one for what it does
- **Change avatar** from a right-click on the picture; Odin, Alexander and Atomos need two clicks so you never use your 1HR by accident
- **Avatar's Favor** button: point at it for what it gives at your skill
- **Zoom:** scroll over the picture to zoom in, right-drag to move it; remembered for each avatar
- **Looks:** a banner and a glowing frame in each avatar's element, and a moving background for each one: notes for Siren, embers for Ifrit, snow for Shiva, bats for Diabolos, a moon for Fenrir, Cait Sith's own dice and more. All can be turned off
- **DressUpPlus:** if your avatar is shown as a monster, the window shows that monster, moving, with its name

![The monster DressUpPlus shows](previews/avatarhud_monster.png) ![Menus](previews/avatarhud_menus.png)

With no avatar out, a row of icons takes its place: click one to summon it, and it grows over a summoning circle until it's out. The last icon is the spirit with the most MP for today's day and weather. Right-click it for 26 layouts, or let the icons stand along the edge of the MiniMap or EquipViewerPlus window, or a frame you draw round anything else.

![The row](previews/avatarhud_row.gif)
![Some of the layouts](previews/avatarhud_layouts.png)

Commands: `//avh` · `theme <name>` · `size <n>` · `animated` · `zoom <1-4>|off` · `row <layout>` · `banner` · `glow` · `back` · `monsters` · `layout a|b` · `window left|right|down|up` · `summon <avatar>` · `release` · `demo` · `reset`. The full list is in the addon's [README](addons/AvatarHUD/README.md). Drag it anywhere, Ctrl + mouse wheel resizes it, settings are per character.

The gear-mode buttons and the Elemental Siphon button work with my SMN gearswap, which isn't public yet; without it they don't show. **It's big:** about 127 MB, nearly all of it animation frames, and it can unpack up to about 100 MB more into its `frames` folder as you use it.

**Two downloads** (GitHub takes no file over 100 MB): unzip both into `Windower/addons/`, they fill the same AvatarHUD folder. Without part 2, Leviathan, Odin, Ramuh, Shiva, Siren and Titan show a still picture and it tells you in chat.

*Pet packet handling and avatar pictures from SMN-HUD by Nalfey (BSD 3-Clause); everything else by Draylo.* [Download](downloads/AvatarHUD.zip) · [Download part 2](downloads/AvatarHUD_part2.zip)

## LimbusScout — Limbus data cards, progress bars and the ???
![LimbusScout](previews/limbusscout_bar3.gif)

A compact bar for Temenos and Apollyon: how many more times you may collect data this week (3/5), one square per floor data card (solid green once every character has it, yellow while only some do; point at one to see who's missing it), a gold frame around the tower or sector you're in, each character's card count, live data bar and matter, and your Units. Double-click it for the full grid with the card icons and a mini map of your floor. Once everyone has every card, or while you hold an unused Code, it pulses gold and the coffer appears.

- `//ls map`: a map of the floor you're on (Remapster's maps from BG Wiki) that follows you between floors, with the teleports pulsing gold, you and your party by name and the ??? once it's been seen, scroll to zoom and hold the right button to move around. Every Temenos and Apollyon floor comes lined up
- `//ls tline`: an in-game line from you to a ??? within 50 yalms (drawn with the TargetLines renderer by MogSafe, bundled)
- Where the ??? is, in a box under the bar: noted when one of your characters sees it, read from the FFXIAH threads (`//ls reports`), or typed in (`//ls spot west 4`). When none is known, click it to report one on [Vana Portal](https://vana-portal.com/limbus); `//ls post` writes your find as a post for the FFXIAH thread
- `//ls disengage`: stop attacking on every character the moment the last one gets this floor's card (off by default)

- When a ??? loads near you, a card shows the distance and direction and pulses gold, faster as you get closer. It lists who still needs this week's Temenos / Apollyon Code; it stays until everyone has had the ???, since it still gives 3,000 Units without a new Code
- Units at the cap pulse red, a clock counts down to the weekly reset, and a green +1 floats up when a character gets a matter
- Auto-targets the ??? when you're close and not fighting; `//ls go` runs you to it
- Animated Aern, Ultima, Spheroid and Omega in the corners, rendered from the game's models; 31 themes; drag anytime, Ctrl + mouse wheel to resize
- Load it on every character: each window reports its own cards, Code and data bar to the others. `//ls main` shows it on one character only. Settings are saved per character

![The map](previews/limbusscout_map_walk.gif) ![The ??? card](previews/limbusscout_qqq.gif)

![The line to the ???](previews/limbusscout_qqq_line.gif)

Commands: `//ls map` · `//ls tline` · `//ls disengage` · `//ls bonus` · `//ls go` · `//ls target` · `//ls code` · `//ls bar` · `//ls theme <name>|next|prev` · `//ls floors <part> <n>` · `//ls demo` · the full list is in the [addon README](addons/LimbusScout/README.md). [Download](downloads/LimbusScout.zip)

---

## AutoTargetPlus — quick, sensible auto-targeting (replaces LimbusTarget)

When your target dies, it moves you to the next monster that's already fighting your party, at once and only once. It never pulls anything new, never picks pets, and never leaves a fight halfway. Works everywhere, not only in Limbus.

- **Fast** (`//atp fast on` with `/autotarget off`): switches the moment your target dies, and puts you back in the fight if the game drops you out.
- **Zone rules:** kinds of monster picked first in a zone. Odyssey (Sheol) comes with **Agon first**; add your own from the window or with `//atp first <names>`.
- **Lock back on** after a weapon swap or blink, **find a target** when you're engaged with none, and a monster you leave or one that uses Invincible goes to the back of the line.
- **Smooth** (off by default, `//atp smooth`): keeps the game's auto-target on so you never drop out, and shows AutoTargetPlus's pick in place of the game's. Outside programs can get in its way: a multibox tool that makes your other characters assist may send them to the game's own pick. If they wander off, leave Smooth off and use Fast.
- **The window** (`//atp`): drag it anywhere, Ctrl + mouse wheel to size it, themes, and Copy To My Other Characters.

Load it on the character the others follow. The fast switching is based on Toast's ATA addon. If LimbusTarget is still in your addons folder, `//atp retire` puts it away. Full details in the [addon README](addons/AutoTargetPlus/README.md). [Download](downloads/AutoTargetPlus.zip)


## Reraise — icon display
![Reraise](previews/reraise.png)

Replaces the constant red text with the Reraise status icon:
- **Have it:** the icon glows and shows where the Reraise came from and the time left, e.g. "RR IV - 42m".
- **Missing it:** the icon is greyed out with a red X.
- **Wears off:** one chat line, a pulse and a chime.
- **Dangerous zones:** a big warning when you enter Sortie, Odyssey, Omen or Dynamis [D] without Reraise.
- **All your characters:** an optional row shows every character's Reraise status in one window.
- **Out of the way:** drag it anywhere, hold Ctrl and scroll over it to resize. It hides while you change zones, in cutscenes and at character select.

Commands: `//rr row` · `icon` · `sound` · `warn` · `size <n>` · `lock` · `testwarn` · `text`

*By DTR (BSD 3-Clause); icon display by Draylo.* [Download](downloads/Reraise.zip)

## TreasurePool — modern treasure pool
![TreasurePool](previews/treasurepool.png)

A draggable treasure pool with item icons, a timer bar for each item, and the current highest lot. `//tpool test` shows sample items.

*By Kenshi (BSD 3-Clause); 3.0+ UI rework by Draylo.* [Download](downloads/TreasurePool.zip)

## InvSpacePlus — bag space panel, and your other characters' bags
![InvSpacePlus](previews/invspaceplus_switch.gif)

A reworked InvSpace. A bordered panel shows how full each bag is, your gil and any currencies you pick, with 31 themes. Drag it anywhere, Ctrl + mouse wheel to resize it, right-click it for every option.

- A strip above the panel shows each logged-in character's free inventory space. Click a box to open that character's bags in a window (inventory, satchel, sack, case; Mog House bags in the Mog House or next to a Nomad Moogle; wardrobes if you turn them on)
- In that window: double-click items to mark them, in any of that character's bags, then right-click a marked one (or use the Drop / Move buttons) to toss them all or move them all to a bag with room (as many as fit, if it's short); double-click empty space to unmark everything. A **Wardrobe** tab shows every wardrobe in one list. Also a blue **Undo** that takes back what was just dropped, right-click an item for junk, protect or **Move to:** another bag (type an amount for stacks), **Toss junk**, and the game's own **Sort**
- Only the character who owns an item ever touches it, using the same requests the game's menus send. Protected and equipped items are never dropped, and dropped items wait in the Recycle Bin until you zone
- "Carried" total, full-bag alert and pulse, auto-hide, gil +/- and currency boxes
- **Find** searches every character's bags for an item, **Gather here** has every character move its copies into the same bag, and junk shows roughly what an NPC would pay
- Optional **auto-toss**: junk that arrives is dropped by itself (never protected or Rare/Ex items, never what you already hold)
- The bag window lists each character's bags **in the same order as their game menu** (read from the game while that bag's menu is open), and **Sort** on the inventory (click twice) does a real sort through that character's own item menu
- While the game's item menu is open, a small box shows **who has the item under the cursor**, and in which bags
- `//isp anon` hides every character name for videos; `//isp demo` makes up the items too
- Settings are saved per character, so several windows never write to the same file

![Move to with an amount](previews/invspaceplus_move.gif)

![Currency boxes](previews/invspaceplus_currencies.gif)

Commands: `//isp menu` · `//isp items add <item>` (the Item Box) · `//isp view <name|me> [bag]` · `//isp find <name>` · `//isp junk|protect add|remove|list <item>` · `//isp others [on|off]` · `//isp wardrobes [on|off]` · `//isp theme <name>|next|prev` · `//isp sync` · the full list is in the [addon README](addons/InvSpacePlus/README.md).

*Based on InvSpace 3.2 by Kenshi (BSD 3-Clause).* [Download](downloads/InvSpacePlus.zip)

---

## EquipViewerPlus — gear panel
![EquipViewerPlus](previews/equipviewerplus_themes.png)

A draggable panel of your equipped gear, reworked from EquipViewer. Drag it anywhere, Ctrl + mouse wheel to resize it, and pick from 31 themes. Hover a slot for the item's name, augments and description.

- Layouts: 4x4 grid, 8x2, one row or one column
- A mark when a slot's gear changes, in the style you choose, with a delay so quick swaps are ignored
- A theme for each job (`//evp job azure`), switched by itself when you change main job; `//evp border off` stays off with every theme
- `//evp sync` copies this character's look and position to your other characters
- Settings are saved per character, so several windows never write to the same file
- `//evp demo` shows a made-up set for testing and screenshots

Commands: `//evp theme <name>|next|prev` · `//evp layout` · `//evp flash <style>` · `//evp sync` · `//evp help` lists the rest.

*Based on EquipViewer 3.3.1 by Tako and Rubenator (BSD 3-Clause).* [Download](downloads/EquipViewerPlus.zip)

---

## Hoxne — Hoxne Ampulla helper with gil counter
![Hoxne](previews/hoxne.png)

For the Hoxne Ampulla ("Double Attack"+100%, 1,000 gil per Double Attack proc). Type `//hoxne` and it equips the Ampulla, waits until it's usable, and uses it. While the effect is up it keeps range/ammo locked so GearSwap doesn't swap it off. When the effect wears off it re-uses it once you're idle, with a countdown ("using in 12s") so you can fit a weapon skill or ability in first.

**Gil counter (optional):** `//hoxne gil` shows how much gil the Ampulla has cost you, e.g. `Gil spent: 145,000 (145 procs)` with `Since: (Dec 03 02:10)` below it. It counts the 1,000-gil charges taken while the effect is on and you're fighting, and keeps the total through reloads and logouts until `//hoxne gil reset`.

- `//hoxne` use it · `//hoxne release` unlock and stop · `//hoxne auto on|off` auto re-use
- `//hoxne gil [on|off]` · `//hoxne gil reset` · `//hoxne test` drag the indicator into place · `//hoxne help`

The Ampulla icon (`hoxne.png`) and the gil icon are included. Settings and the gil total are per character. [Download](downloads/Hoxne.zip)

## Segments — MOG SEGMENTS counter for Odyssey
![Segments](previews/segments.gif)

Counts your Moogle Segments in Odyssey (Sheol A, B and C). It stays hidden everywhere else and appears by itself when you zone into Sheol. The camera moogle projects this run's haul as a hologram, and every time you gain segments he turns round to film it while the number counts up. The panel shows your total, your total on entry, and your last and best runs.

- **Monster parade:** a little train runs along the bottom of the panel. Mamool Ja, Lamia, Orc, Yagudo and friends chase a panicking moogle to one side. After a short pause the moogle in sunglasses comes back the other way, chasing Medusa, a Troll, the Mamool Ja king, a Skeleton, a Quadav, a Flan, a Soulflayer and a Wyrm, and lobbing Mog Bombs at their heels.
- **Agon Halo:** the halo from the game turns in the corner of the panel.
- **Agon corner:** under "Last", a little animated picture of the floor's Agon beastmen once one is near (the kings on the last floor too), with Unbroken / Breached / Shattered. The picture falls over when they're all defeated.
- **Pop box (`//seg pop`):** the Notorious Monsters you can pop in this Sheol, the item each takes, how many you have and how many it needs. Click one to move the items to your inventory and trade them at the nearest Ethereal Junction or ??? (no need to target it). It learns how many items each NM takes as you kill it more.
- **Sheol map (`//seg map`):** each floor's map with where you are, the halo, the Ethereal Junctions, the confluxes and your party. Scroll over it to zoom.
- **Mob info:** what your target in Sheol takes from slashing, piercing and blunt, its best element, and a skull if Cruel Joke works on it. Above the head of the monster you're targeting, or in a small box with every element (`//seg info box`).
- **Izzat:** what you're holding, on the panel, and what you earned after the run.
- **Moogle Mastery:** your mastery for each Sheol, read from the game's messages.
- **Back in Rabao:** when Odyssey sends you back, a moogle walks up to the camera and throws a Mog Bomb at you. The POW shows the run's segments and your new total, and stays up as long as you like (`//seg bomb stay`). `//seg summary` brings the last run's numbers back.
- **Moglophone (`//seg phone`):** off until you turn it on with `//seg phone on`. Then each of your characters near the ??? in Rabao asks the moogle for the Moglophone (walking up from up to 25 yalms), notes how long is left if it's too early, and takes it when the 20 hour wait is over. Your characters take turns, and a movement key stops a walk. `//seg phone` opens a window showing who has one and when the next is ready.
- **Accurate totals:** live gains come from the chat messages, so the animation is instant. A few seconds after a burst of gains it checks your real total, the same way the Currencies menu does, so the count corrects itself if a message was missed. The end-of-run result comes from your total before and after, so the vortex bonus is included.

Commands:
- `//seg` show the numbers in chat · `//seg reset` restart this run's count
- `//seg hide` hides the panel in Sheol too, still counting, until `//seg show` · outside Sheol, `//seg show` brings it up so you can drag it into place (from anywhere on it)
- `//seg info on|off|head|box|demo|reset` · `//seg izzat on|off` · `//seg summary` · `//seg bomb <seconds>|stay`
- `//seg test` play a pretend gain to see the animation · `//seg size <n>` scale the panel
- `//seg parade on|off` · `//seg halo on|off` · `//seg rabao on|off` · `//seg bomb` play the Rabao bomb now
- `//seg mog off` plain panel without the moogles (it then shows a moogle item icon read from your game files)
- `//seg agon on|off|demo` · `//seg pop [name]` · `//seg map` · `//seg mastery <A|B|C> <n>` set your mastery by hand
- `//seg phone` the Moglophone window · `//seg phone on|off` · `//seg phone now|all` ask now · `//seg phone walk on|off` · `//seg phone help` the rest
- `//seg main` on the character you play: your other windows only note their segments and gil at the start and end of a run · `//seg main off` · `//seg tally` show everyone's last run

All the moogles and monsters were rendered by Draylo from the game's own models, so the download is about 45 MB. Sheol maps drawn by Deridjian for BG Wiki, used with credit; floor positions from ffxicreator's Minimaps addon. Mob info numbers are SheolHelper's (Marian Arlt / Deridjian, BSD). The helper that finds the monster's head on screen uses code from TargetRing. Item icons are read by icon_extractor (Rubenator, BSD). Each character keeps its own file. [Download](downloads/Segments.zip)

## SkillchainsPlus — styled skillchain helper with in-game effects
![SkillchainsPlus](previews/skillchains.gif)

Ivaar's Skillchains (with Nsane's Prema/Aeonic features), reworked and now called SkillchainsPlus. It shows which weapon skill, spell or pet ability continues or closes the current skillchain, now in a styled box with property icons, the game's weapon skill icons and a timer bar. Behind the box, each skillchain plays its own effect: Liquefaction burns, Scission throws up rock pillars, Distortion freezes into ice spikes and shatters, and Light and Darkness get Holy and Nether Blast rune circles. Lv.3 and Lv.4 chains are bigger.

![All skillchain effects](previews/skillchains_effects.png)

- **Only your party's skillchains:** it counts weapon skills and spells from you, your party, your alliance and their pets and trusts, and shows nothing on a monster someone else has claimed. `//sc partyonly` switches it off
- **Replaces Skillchains:** if the old Skillchains folder is still there, it asks once: `//sc retire` renames it to `SkillchainsOLD` so it can't be loaded by mistake (`//sc retire undo` puts it back). If you used my earlier Skillchains, your settings and profiles come along
- `//sc test savage` · `//sc test frag` · `//sc test savage frag` try a weapon skill and/or skillchain (short names work)
- `//sc test spell {Sinker Drill} dist` blue magic tests · `//sc test spell` lists your set blue magic
- `//sc fx elements|simple` full effects or a lighter style · `//sc fx size|width|height <n>` · `//sc fx off`
- `//sc profile save <name> all` save your settings and load them on every character · `//sc profile load <name> [all]`
- Ctrl + mouse wheel over the box (or `//sc size <n>`) to resize · `//sc center` brings it back if it's off screen

Full command list in the addon's [README](addons/SkillchainsPlus/README.md). The effect frames were rendered from FFXI's own effect files, so the download is about 45 MB.

*By Ivaar (BSD 3-Clause), additional features by Nsane; UI and effects by Draylo.* [Download](downloads/SkillchainsPlus.zip)

## Libra — your target, big and clear
![Libra](previews/libra2_diamond_dust.gif)

**New in 2.0 (a work in progress):** names, HP bars, rings, shields, holograms and how monsters die, drawn right in the game's world. Type `//libra`: Basics, the first page, has what most people change.

- **Names and HP bars** in the world in place of the game's own, with debuffs, about 60 living backgrounds and 28 target arrows made from the game's models
- **Rings,** over 400 of them, from the game's own spell effects, for your target, you, your party, doors and things
- **Shields** for buffs, ailments, abilities, two-hours, any spell and hits taken, each one yours to change
- **Kills:** over 50 ways for a monster to go, with sounds, and something to watch over the fallen
- **Holograms:** where a move will land and whether you're safe, magic bursts, your TP, low HP
- **12 ready-made sets** to try with one click (`//libra set list`), your own, and sets that change by themselves

![Names and HP bars](previews/libra2_names_in_world.gif) ![Rings](previews/libra2_rings.gif)

![Danger](previews/libra2_danger.gif) ![Shields](previews/libra2_asylum.gif)

![Kills](previews/libra2_kills.gif) ![Settings](previews/libra2_settings.png)

A target display with FocusTarget's clean look and claim colours and the target parts of Bars: the monster's name big and centred with its HP, what it's casting or readying and on whom, and every debuff on it with a timer. Every hit also gets its own effect on the bar, matched to the attack.

![Libra in a fight](previews/libra_fight.jpg)

- **Hit effects:** the HP a hit takes comes off by element for spells, by slash, blunt or pierce for weapon skills, by property for skillchains, with Meteor, Comet, drains and Blue Magic getting their own. Seven bar styles, or the plain falling chunk
- **Moments:** Resist, Miss, Evade, Parry, Block, Counter, Stoneskin, Phalanx, an enfeeble landing, No Effect, Cure, Song and the Killing Blow pop up on the bar
- **Learns real debuff durations,** handy for Blue Magic: it keeps your last 8 real times per spell and per monster kind, learns Stun by cast number, and shows a +seconds counter while a guessed time runs over
- **Level, job and ID right on your target** (off to start): `//libra overhead target`. It sits under the monster's HP bar, and you can drag it anywhere: above the name, beside the bar or on its body. It keeps that spot on every target as the camera zooms and turns
- The same on the target bar, each with its own switch: `//libra level`, `//libra id`, `//libra jobs everywhere` (about 5,000 monsters). On a small line above the name, or level with it: `//libra beside`
- **Aggro list** with who each monster is on, and **monsters' jobs** in Dynamis - Divergence, or everywhere
- **Your actions bar** with cast times, a **sub target bar**, your buffs and your party's, and what took each HP chunk: `-12,345 (SB)`
- **HP bars over heads:** over party members, yourself and monsters, with the same effects. On from the start; `//libra overhead` turns them off, `//libra overhead setup` drags them into place. Monsters' bars sit just under their names at any zoom; drag the one on your target to move them all

![Level, job and ID on the monster](previews/libra_on_monster.png)

![Drag it where you want it](previews/libra_info_drag.gif) ![Just under the name, near or far](previews/libra_name_gap.gif)

![Hit effects](previews/libra_hit_effects.gif) ![Over-head bars](previews/libra_overhead_chunks.gif)

Commands: `//libra` (settings window) · `set <name>` · `name` · `ring` · `shield` · `sound` · `focus` · `lite` · `theme <name>` · `size <n>` · `self` · `sub` · `overhead` · `aggro` · `jobs` · `chunknames` · `dur <debuff> <seconds>` · `demo` · `anon` · `sync`. The full list is in the addon's [README](addons/Libra/README.md). Drag it anywhere, Ctrl + mouse wheel resizes it, settings are per character.

The effects were rendered from FFXI's own effect files and come packed in two files that Libra unpacks the first time it loads, so the download is about 93 MB. What's drawn in the world needs small helpers (`libs/`, source in `src/`); each looks before it reads and stops by itself if the game isn't as it expects.

*Look and element icons from FocusTarget by Xurion; target and aggro ideas and the Dynamis job list from Bars by Keylesta; monsters' levels and jobs from Kenshi's InfoBar, BG Wiki and FFXIclopedia; helpers built on Broguypal's TargetRing and SceneHook (BSD 3-Clause), the camera from Genoxd's ffxi_world_draw; notorious monsters and doors from LandSandBoat; everything else by Draylo.* [Download](downloads/Libra.zip)

---

## PeculiarFoes — Peculiar Foes RoE helper
![PeculiarFoes](previews/peculiarfoes.png)

For the monthly Peculiar Foes objectives (Records of Eminence > Other > RoE Quests 4). Click a foe and it sets the objective on your party, shows the quickest way there, and points you to the Peculiar Footprints with an arrow and a map. When you finish one, it plays a short celebration and moves on to the next by itself.

- **Tracker:** the foe (rendered from the game's own models), its zone and map square, "Getting there" steps, and in the zone an arrow with the distance to the footprints
- **Map:** a close-up around the footprints with you marked. Double-click it for the whole floor beside the panel; scroll over it to zoom, double-click to close
- **Party view:** everyone in your party running the addon, one pip per foe, with a dot for whether their current foe is set in RoE and a "Set all" button
- **Full RoE list:** picks which objective to remove, from a list beside the panel. With several characters full, each gets a tab, so you can pick for all of them from one window
- **Stays out of the way:** folds to its title bar while your party fights the foe, and opens again for the kill. After all 15 it points you to Elijah, then hides itself until the next monthly update
- **Who has it?** At an empty spot it says who has the foe claimed and its HP; click to open a /tell to them
- **Show only what you want:** turn off the picture, the map and arrow, or the party list, or use simple mode (just the title bar, while the next foe is still set by itself and your party still links)

![PeculiarFoes big map](previews/peculiarfoes_map.png)

- `//pfoes` show or hide · `//pfoes set <1-15>` · `next` · `track <1-15>` · `scan` · `reset`
- `//pfoes demo` the kill celebration and sound · `//pfoes anon` invented names for screenshots
- `//pfoes sync [off]` your other characters copy this panel's place and size · `//pfoes link party|view|all` who counts as your party
- `//pfoes picture|map|party on|off` · `//pfoes simple on|off`
- Drag to move · CTRL + mouse wheel to resize

The completion sound is `snd/complete.wav`; swap it for any WAV you like. Full details in the addon's [README](addons/PeculiarFoes/README.md).

*Footprint positions and objective names from LandSandBoat (GPL-3.0); routes from BG-Wiki; monster renders and panel art by Draylo.* [Download](downloads/PeculiarFoes.zip)

---

## XivParty — a party list that replaces the game's own
![XivParty covering the game's party list](previews/xivparty_cover.gif)

Tylas's XivParty, reworked so it can sit right on top of the game's party list and take its place. `//xp cover` drops it into the lower right corner on a solid box that hides the original menu completely: the list grows upward like the game's does, buff icons fan out to the left, and the zone name of anyone in another area stays on screen. The box comes in 31 colour themes.

What you get over the game's menu: HP, MP and TP as bars and numbers, every member's buffs and debuffs, distance, an animated moogle in each job's Artifact hat (trusts show their own animated head and chest), and what each person is doing right now. Spells and items in progress show in white over the MP bar, finished spells, abilities and weapon skills in gold, interruptions in red. The party leader's picture has a pulsing gold border. New buffs the icon pack doesn't cover (the new Limbus ones, for example) use the real icon from your own game files.

- `//xp menu` a Settings window: bar length and thickness, text sizes, row height, theme and more, picked from lists · `//xp compact on` HP, MP and TP stacked for a much narrower list · `//xp sync` the same look on all your characters
- `//xp cover` put it over the game's party list in one go · `//xp solid on|off` the solid box on its own
- `//xp theme <name>|next|prev` box colours (also on AddonManager's `//adm theme`) · `//xp buffs left|right` which side the buffs go
- Buff timers like the game's own, on every character you multibox: `//xp timers on` · `all|only` · `add|remove <name>` · `corner|above`

![Buff timers](previews/xivparty_timers.gif)

- Each member's buffs sit in a see-through box sized to how many they have: `//xp buffbox <0-100>` opacity · `//xp buffbox attach on` joins them onto the party box like tabs · `//xp buffbox theme <name>|same` their own colours
- Drag to move at any time (a quick click still targets) · CTRL while dragging for grid snap · CTRL + mouse wheel to resize
- `//xp moogles off` job helmets instead of moogles: random Artifact, Relic or Empyrean ones each zone, from your own game files
- `//xp portraits big|small` big framed portraits in a party, rows made taller to fit (the leader keeps the gold ring)
- `//xp leaderglow pulse|steady|off` the gold border round the party leader
- `//xp showemptyrows party` the full box in a party, just your own row while solo (`on` always, `off` never)
- `//xp release trusts` releases all your trusts at once (or `//xp disband`) · `//xp release <name>` just one
- `//xp anon` shows everyone as Player1, Player2... for videos · `//xp showcase` a sample party for screenshots
- Solo, the box is taller with a doubled job picture and a target line: name, distance, ID and HP (`//xp solo on|off`); in a party the same target line sits on a small tab above the box
- Settings are saved per character, so multiboxed windows never overwrite each other, and AddonManager's sync copies one character's look to the rest

All of the original commands still work, see the addon's [README](addons/XivParty/README.md). Party actions were inspired by Bars by Key (Keylesta@Valefor).

*By Tylas (BSD 3-Clause); changes by Draylo.* [Download](downloads/XivParty.zip)

---

## FFXI Sound Browser — find and save the game's sound effects
![FFXI Sound Browser](previews/ffxi_sound_browser.png)

**A Windows program, not a Windower addon.** It plays FFXI's sound effects from your own game folder, sorted by what they belong to, and saves the ones you like as WAV, which is the format addons need. About 9,000 sounds have names.

- **Categories:** menus, spells, abilities, weapon skills, monster voices (idle, attack, hurt, death) and moves, character voices, footsteps and zones, with a search box and a length filter
- **Quick listening:** ↑ / ↓ to move through the list, S to star a sound, or let it play through by itself
- **No game files included:** it needs FFXI installed, only reads the game folder and doesn't use the internet
- It finds the game by itself, or use Browse, and remembers your stars

Unzip it anywhere and open `FFXI Sound Browser.exe` (Windows 10 or 11). Windows may show "Windows protected your PC" because the program isn't signed with a paid certificate; the full source is in the zip if you'd rather build it yourself. The sounds belong to Square Enix.

*By Draylo. Names from the [AltanaViewer](https://github.com/voliathon/AltanaViewer) lists (voliathon and many contributors); format details from vgmstream; ATRAC3 decoder from FFmpeg (LGPL 2.1), via PPSSPP.* [Download](downloads/FFXI-Sound-Browser.zip)

---

## BuffBar — bigger buff and debuff icons, the important ones big
![BuffBar](previews/buffbar_show_big.gif)

Your buffs and debuffs with bigger icons and the time left under each one. Right-click a buff > **Show Big** to put it at the front at full size (your avatar's Favor starts big). Debuffs too: one at a time, or **all debuffs big** at once (`//bb big debuffs`). Ctrl + mouse wheel resizes the bar, and you can drag it any time.

**Important:** turn off the game's own status timers (**Config > Misc. 3 > Timer Display: Off**), and use [TimersPlus](addons/TimersPlus) alongside BuffBar for recasts, target debuffs and party buffs.

- Songs, rolls and runes kept together in groups, with 15 border looks, 12 effects (Moogle Chase included) and game-themed colours to pick
- A Settings window (`//bb`) with a live preview, and an Arrange window to drag your buffs into your own order
- See-through (or hidden) while the macro bar is up
- Cancel a buff from its right-click menu. In the game's buff menu the bar lines up with the game's cursor
- Hides in cutscenes. 31 themes, per-character settings, `//bb sync`, `//bb demo`
- Comes with an empty status icon file for [XIPivot](https://github.com/HealsCodes/XIPivot), to hide the game's own small icons (optional; see the addon README)

![Debuffs shown big](previews/buffbar_debuffs.gif)

![Moogle Chase](previews/BuffBar_Moogle_Chase.gif)

Commands: `//bb big|small <buff>` · `//bb big debuffs` · `//bb size <0.5-3>` · `//bb row <n>` · `//bb theme <name>|next|prev` · `//bb sync` · `//bb demo` · the full list is in the [addon README](addons/BuffBar/README.md).

*Buff icons by KenshiDRK. By Draylo.* [Download](downloads/BuffBar.zip)

---

## TimersPlus — buff, recast, target and party timers, set up with the mouse
![TimersPlus](previews/timersplus_preview.gif)

A Lua replacement for Windower's Timers plugin. Buffs and debuffs on you, what you cast on others (songs, rolls, Haste, Geo...), debuffs on your target (yours and others', greyed), and your recasts. Each kind goes in the main panel, in a box of its own, or nowhere; drag anything any time, Ctrl + mouse wheel resizes it, and `//tmr setup` opens a settings window where everything is a click.

- Learns real durations: when a song or debuff wears off, its time is remembered, so your gear's bonus is picked up by itself
- Shows where a buff came from (`Blink (Occultation)`, `Haste (Haste II)`), shadow counts, Stoneskin and other buff strengths
- Sleeping mobs, immunities, missing-buff and READY alerts, a recast box beside the game's magic menu
- Takes over the Timers plugin's commands, so GearSwap files that make timers keep working
- 31 themes, per-character settings, `//tmr sync`, `//tmr demo`
- Goes with [BuffBar](addons/BuffBar): BuffBar is your status icons, TimersPlus is everything else

![Target debuffs and recasts](previews/timersplus_target_and_menu.gif)

Commands: `//tmr setup` · `//tmr dur <name> <seconds>` · `//tmr theme <name>|next|prev` · `//tmr sync` · `//tmr demo` · the full list is in the [addon README](addons/TimersPlus/README.md).

*Recast icons from KenshiDRK's XiView; icon_extractor by Rubenator. By Draylo.* [Download](downloads/TimersPlus.zip)

---

## MiniMap — a map of your zone, with everyone on it
![MiniMap](https://raw.githubusercontent.com/Draylo-Azure/FFXI-Windower-Addons/minimap-previews/previews/minimap_preview.gif)

A map of the zone you're in, in the spirit of Windower's FFXIDB minimap, with new code. Monsters are drawn from their own models (turning, walking, fighting and falling), your party in your lockstyles, mounts ridden the way each is ridden, and your other characters in their own colour.

- You stay in the middle and the map glides by under you; everyone on it glides too (`//mmp pan off` for steps)
- Smooth zoom in 33 steps, and up to four circles around you, each its own distance and colour (`//mmp range 21 red`)
- Double-click for the big map: every kind of monster on it, with its loot, and `//mmp find <name>`
- Double-click a spot on the big map for the shortest walk there (confluxes, portals and waypoints when quicker)
- Abyssea: NMs where they usually pop, the time left, buttons to hide chests
- Maps for places the game has none of: every floor of Temenos and Apollyon (picked by itself), and the Mog Garden, drawn as you walk it
- Sortie: the whole map at once, both floors, every sector in its colour, with gates, dead ends and what's in each room
- Quest and mission !! over the NPCs with something for you: point at one for what to bring and the reward, right-click it for a route there
- Mhaura shows which Ambuscade primers you have, Rabao when your next Moglophone is ready
- Sneak and Invisible icons beside the small map: a click uses your best option, a right-click does all your characters, or the party by Accession
- Zones with several maps: click the small up/down signs on the big map to see the next one, with its monsters, NMs and routes
- NMs and ??? spots where they usually are, in nearly every zone
- Click an exit on the big map to look at the next zone; your own pins; a compass bar (`//mmp bar`); gates, lifts and ships as they are right now
- Zoom Per Zone: click the magnifier under the small map and each zone keeps its own zoom
- Maps from your own game files (XIPivot map packs like Remapster and Map Pack if you have them: pick one for every zone, or per zone); 18 shapes, 31 themes, per-character settings, `//mmp sync`, `//mmp demo`

**Two downloads** (GitHub takes no file over 100 MB): unzip both into `Windower/addons/`, they fill the same MiniMap folder. Without part 2, monsters stay still.

![Sortie's whole map](https://raw.githubusercontent.com/Draylo-Azure/FFXI-Windower-Addons/main/previews/minimap_sortie.png)

![Sneak and Invisible beside the map](https://raw.githubusercontent.com/Draylo-Azure/FFXI-Windower-Addons/main/previews/minimap_sneak.png)

**Optional: painted maps.** 331 maps redrawn with grass, water and cliffs, for maps the Remapster pack doesn't cover. Four zips (about 310 MB), unzipped into `Windower/addons/` the same way: [1](https://github.com/Draylo-Azure/FFXI-Windower-Addons/raw/minimap-painted/MiniMap_painted_1.zip) · [2](https://github.com/Draylo-Azure/FFXI-Windower-Addons/raw/minimap-painted/MiniMap_painted_2.zip) · [3](https://github.com/Draylo-Azure/FFXI-Windower-Addons/raw/minimap-painted/MiniMap_painted_3.zip) · [4](https://github.com/Draylo-Azure/FFXI-Windower-Addons/raw/minimap-painted/MiniMap_painted_4.zip). Right-click the map > Map Style swaps between Painted and Original, zone by zone or everywhere.

![A painted map](https://raw.githubusercontent.com/Draylo-Azure/FFXI-Windower-Addons/minimap-painted/painted_preview.jpg)

*Navmeshes, places, drops and quest data from LandSandBoat; map details from ffxidb-minimap-patches; avatar pictures from SMN-HUD by Nalfey; zone scenery from Bryenne's Tourist; Temenos, Apollyon and Sortie maps drawn from LandSandBoat's navmeshes; Sortie's gates, keys and rooms from players' maps (Remapster, Cerberus.Kylos on FFXIAH, bg-wiki.com). Ships, and reading gates, lifts and ships, from Remapster by Akaden and Spalose (Apache 2.0). By Draylo.* [Download](downloads/MiniMap.zip) · [Download part 2](downloads/MiniMap_part2.zip)

## RandomMountPlus — your mounts in a window, random mounts for everyone
![RandomMountPlus](previews/randommountplus/rmp_mounts.gif)

An update of RandomMount by Xurion of Bismarck. `//rm` puts each of your characters on a different random mount (riding: everyone gets off); `//rm setup` opens a window with every mount and its own moving picture.

- `//rm moogle` (or mog, pot, chair...) calls a mount by name, for everyone or just this character (`here`)
- Favourite mounts per area, a block list, and music while riding (any song in the game, heard first)
- Collection: which mounts each character owns, and how often each was called
- Drag any time, Ctrl + wheel to resize, 31 themes, per-character settings, `//rm sync`, `//rm demo`
- If the old RandomMount is still there, `//rm retire` renames its folder to RandomMountOLD

*Based on RandomMount by Xurion of Bismarck; song names from setbgm. By Draylo.* [Download](downloads/RandomMountPlus.zip)

## PhantomGemPlus — phantom gems for everyone at once, by text or in a window
![PhantomGemPlus](previews/phantomgemplus.gif)

Buys the key items for the high-tier mission battlefields with merit points, on one character or on all of yours at the same time. All 27, up to Ode of Life Bestowing. A rewrite of PhantomGem by Wiener and DTR.

**Just text, no window:** everything works by typing. `//pg auto off` and the window never opens by itself.

- `//pg shadow lord` for this character, `//pg all shadow lord dawn odin` for everyone, `//pg <character> <gem>` for one or several of them
- `//pg monthly` says what this month's Records of Eminence battlefield is. `//pg all monthly` buys its gem, `//pg all monthly set` puts the objective on everyone's list
- `//pg all free <gem>` takes the campaign's free gem of the day
- The old short names (`aahm`, `dm`, `cod` ...), bosses, battlefields and numbers 0-26 all work: `//pg list`

**The window** (`//pg`, or walk up to the NPC; it closes when you walk away):

- Click gems, press Buy. Everyone, Just Me, or right-click Just Me to choose which characters get them
- **Merits or Free Box:** pay with merits, or take the free gem from the Phantom Gems Box during a campaign (take one by hand once first, so it learns the box's menu)
- **Monthly**, at the top: click it to set this month's objective and pick its gem. It's read from your own game files, so it changes with the game
- Everyone's merits and the gems they hold. Nobody buys one they have already, can't afford or haven't unlocked
- **Everything you see or hear is a switch:** backgrounds, moving models (off to start), sounds, opening at the NPC, walking up, size and 31 themes

![Still pictures, as it starts out](previews/phantomgemplus_still.png)
![This month's objective](previews/phantomgemplus_monthly.png)
![Options](previews/phantomgemplus_options.png)

If the old PhantomGem is still there, `//pg retire` renames its folder to PhantomGemOLD. More in the [addon README](addons/PhantomGemPlus/README.md).

*Rewritten from PhantomGem by Wiener and DTR (BSD 3-Clause). By Draylo.* [Download](downloads/PhantomGemPlus.zip)

## Vanish — hide players, NPCs, pets and monsters on your own screen
`//van` opens a small window to hide other players, town NPCs, other people's trusts and pets, dead or idle monsters, Geomancer circles and other people's spell effects: always, only while you fight, or only near entrances and confluxes.

- `//van <name>` hides one player next to you; `//van <t>` hides your target (a monster alone, by its ID)
- `//van only <t>` hides every monster except the ones you pick, for lottery NMs
- `//van entry`, `//van focus`, `//van peek`; your party, your other characters and useful NPCs always stay unless you change that
- Per-character settings, `//van sync`, `//van help` for everything

**What it sends to the server:** hiding is on your screen only. To show someone again it asks the server for that character's details, with the same request the game itself sends (at most five a second).

*Entrance positions from LandSandBoat. By Draylo.* [Download](downloads/Vanish.zip)


## DressUpPlus — be any monster, NPC or gear in the game (beta)
![DressUpPlus](previews/dressupplus_fight.gif)

Turn yourself, your trusts, your pets, other players, NPCs or the enemy in front of you into any monster or NPC in the game, at any size, on your own screen. They fight with that monster's own attacks and moves, pets arrive in their own way, and `//dup odin 2` is something the game never gave us: Odin on foot, with moves made from his cutscenes.

**Beta:** there are over 2,000 models, and many are still being worked on. Please report any that look wrong, with the monster's name and what you saw.

![Sizes](previews/dressupplus_sizes.gif) ![Trusts as monsters](previews/dressupplus_trusts.gif)
![Odin on foot](previews/dressupplus_odin2.gif) ![Christmas Rosulatia](previews/dressupplus_rosulatia.gif) ![Santa Leafkin in game](previews/dressupplus_santa.gif)

- **By name:** `//dup tonberry`, `//dup random`, or `//dup` for the window with a picture you can turn
- **Anyone:** `//dup <t> alexander` for whoever you target, `//dup trusts random`, `//dup pet bahamut`, `//dup all random`
- **Their own moves:** weapon skills, abilities, Blood Pacts and blue magic show as something that body really does. `//dup play` shows them without a fight
- **Made for this addon:** Odin on foot (`//dup odin 2`), a Santa Leafkin (`//dup santa leafkin`), a Christmas Rosulatia with glowing lights (`//dup christmas rosulatia`) and a Christmas Cait Sith (`//dup christmas cait sith`)
- **Any size:** `//dup scale 200`, `giant`, `tiny`; the camera follows if you have XICamera
- **Gear too:** any piece, set, race or face, saved looks (also by job), and no blinking when you swap
- **No glow on other players' weapons:** `//dup glow off` shows their finished relic, mythic, empyrean and prime weapons without it. Yours and your own characters' keep it
- `//dup normal` is yourself again, `//dup help` shows every command, ready to click. The full list is in [COMMANDS.md](addons/DressUpPlus/COMMANDS.md)

[XIPivot](https://github.com/HealsCodes/XIPivot) is optional, but needed for Odin on foot, the Santa Leafkin, the Christmas Rosulatia, the Christmas Cait Sith and NPCs that learn to fight. The monsters, motions and sounds come from your own copy of the game, and no game file is changed. How you look is never sent to the server. Small helpers in `libs` (source in `src/`) change the running game's memory for sizes, pet names and casting; the [README](addons/DressUpPlus/README.md) says exactly what they do.

*A rework of DressUp by Cairthenn (BSD 3-Clause), with numbers and names from LandSandBoat (GPL-3.0) and a memory helper from Hokuten's XICamera (BSD 3-Clause). DressUpPlus is under the GPL-3.0. By Draylo.* [Download](downloads/DressUpPlus.zip)

## Anon — other names for everyone, on your own screen
![Anon](previews/anon.png)

`//anon` gives every player another name on your screen only, for streams, videos and screenshots: in your addons, the chat log, over heads, the target bar, the party list, the linkshell members list and your game window's title. Linkshells get made-up names too. Turn it off and the real names come back.

- Random names, or your own choice: `//anon Corwin` for you, `//anon <name> <new name>` or `//anon <t> <new name>` for someone else
- Your other characters keep the same names in every game window; `//anon on here` / `off here` for one window only
- `//anon look` opens a window to pick the gear you seem to wear, with item pictures and a preview of your character; `//anon look random` for a matching set
- `//anon members all | mine | off`: the linkshell members list for everyone, only you and your characters, or real names (open the list once before streaming: the first time can take a few seconds)
- `//anon game light | off` if you'd rather the names the game draws itself stay real; `//anon demo` for screenshots, `//anon help` for everything

**Install:** unzip into `Windower/addons/` (it also puts `anon_names.lua` in `addons/libs`), then `//anon fix` once and restart your game windows, so your other addons show the names too. `//anon fix` adds one line to `libs/texts.lua` and `libs/functions.lua` and keeps copies of the old ones.

**What it sends to the server:** nothing about names: they're only changed on your screen. The fake gear is too, as DressUp does it. Programs outside Windower that read the game's memory (Tako, for one) see the shown names, so close them while it's on.

*Idea and linkshell names from Lili's WitnessProtection; SceneHook and TargetRing by Broguypal. By Draylo.* [Download](downloads/Anon.zip)

## Notes

- **Terms of service:** like all Windower addons, these are against Square Enix's terms of service in principle. AutoTargetPlus changes your target and can engage and disengage on its own (the same requests the game sends; in Smooth mode it also shows its own pick in place of the game's auto-target pick), Hoxne equips and uses the Ampulla on its own, PeculiarFoes sets and removes Records of Eminence objectives (the same request the RoE menu sends), PhantomGemPlus buys gems by answering the NPC's menu, walks your characters up to the NPC (a switch turns that off) and sets the monthly objective when you ask, AvatarHUD uses blood pacts, Avatar's Favor and summons when you click them, and InvSpacePlus drops, moves and sorts items when you ask it to (the same requests the item menus send; its inventory Sort presses that character's own menu keys). BuffBar cancels a buff when you click Cancel This Buff (the same request as the game's own menu). InvSpacePlus' small helper (`libs/_ISPMenu5.dll`, source in `src/`), BuffBar's (`libs/_BuffMenu2.dll`) and TimersPlus' (`libs/_TimersMenu3.dll`) only read the game's memory, never write to it. AvatarHUD's helper (`libs/_AvatarLook4.dll`, source in `src/`) only reads the game's model files. DressUpPlus changes only what your own screen shows, but its helpers (source in `src/`, and `_WindowerMemory.dll` from XICamera) do write to the running game's memory, and it now and then asks the server to say again what somebody looks like. Libra only displays things and sends nothing to the server; its helper (`libs/_LibraEyes7.dll`, source in `src/`) only works out where things are drawn on screen, another (`libs/_LibraBody1.dll`) does something only if you use the XIris renderer: while a body effect is on, it points the game's two drawing calls XIris uses at itself, in the running game's memory, and puts them back afterwards, and Libra reads (never changes) the game's own model files to find where a monster's name goes. Use them at your own risk.
- **Built with AI help:** written with Claude and tested on my own multibox setup. Bug reports are welcome in the Issues tab.
- **Licence:** DressUpPlus is under the GPL-3.0 (its folder has the full text). AutoTargetPlus (based on Toast's ATA, also BSD 3-Clause) and Draylo's additions are BSD 3-Clause (see [`LICENSE`](LICENSE)). AddonManager (Byrth's plugin_manager), WyvHUD (Nalfey), Reraise (DTR), TreasurePool and InvSpacePlus (Kenshi), SkillchainsPlus (Ivaar's Skillchains), XivParty (Tylas), PhantomGemPlus (Wiener and DTR's PhantomGem) and AvatarHUD's SMN-HUD parts (Nalfey) keep their original authors' licences, which are in their files. Every addon folder and zip has its license inside. **Sharing a changed version?** You're welcome to, as long as you keep the copyright notices and the license with it, and please link back here. Got an idea or a fix? Send it to me and I'll credit you.
- **Credits:** thanks to Byrth (plugin_manager), Nalfey, DTR, Wiener (PhantomGem), Kenshi, Ivaar and Nsane (Skillchains), Tylas (XivParty), KenshiDRK (the buff icons in BuffBar and XivParty, XiView), Heals (XIPivot), Key / Keylesta (Bars, the idea for party actions and Libra's target and aggro parts), Xurion (FocusTarget, Libra's look), Rubenator (icon_extractor), LandSandBoat and BG-Wiki (PeculiarFoes' footprint positions, objective names and routes; InvSpacePlus' sell prices), Remapster (LimbusScout's floor maps, via BG Wiki), Soverance Studios (Vanalytics, which AvatarHUD's model reader learned from), MogSafe and Broguypal (TargetLines and SceneHook, LimbusScout's in-game line to the ???) and the Windower team.
- **Item icons:** Reraise and TreasurePool pull icons from your own game files the first time they're needed. SkillchainsPlus is the exception: it includes weapon skill icons and effect frames rendered from the game files.
