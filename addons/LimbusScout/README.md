# LimbusScout

A helper for the new Limbus (Temenos and Apollyon): which floor data cards each of your characters has, how far along each one is on the current floor's data bar, a map of the floor you're on with its teleports, and where the ??? is, with who still needs this week's Code from it.

Load it on every character you bring in. Each window reports its own cards, Code and data bar to the others. If you only want to see it on one character, type `//ls main` there: the other windows hide the bar, the card and the alerts, and keep reporting in the background.

## The data card bar

A compact bar shows up in Temenos and Apollyon. **Right-click it** to lay it out **Across** (two lines) or **Down** (a column: monster, zone, one row per tower or sector, one row per character, Units, the chest and the other monster), and to show **Full Names** or **Short Names**. Each layout keeps its own size, so you can make the Down bar smaller than the Across one.

![The Down layout](../../previews/limbusscout_down_codes.png)

- **This week's Code:** a Temenos or Apollyon Code icon with a green tick sits in front of each character who already got this week's Code from the ??? in that zone; no icon means they still need it. In the full grid the Code icon sits before each character's matter: bright with a tick once they have it, faint until then. Point at a character to read it too.

- **Top line:** how many more times you may collect data this week (like 3/5, from the Operator's "You may collect data 3 more times" after a chest; 5/5 again after the weekly reset), the zone, how many cards everyone has (like 5/15), and one small square per card, grouped by tower or sector (N W E C in Temenos, NW SW NE SE in Apollyon). Solid green means everyone has it, yellow means most, dim yellow means some, and grey means nobody yet. The tower or sector you're in has a gold frame, and the floor you're on has a red line under its square with its number above it.
- **The part you're in** (the tower or sector) gets a gold frame around its letter and squares, and it moves as you go from tower to tower. In the full grid its name turns gold.
- **Point at a square** to see who's missing it ("West F2: missing Cairn, Faro"), or at a character for their full name, cards held, data bar and the cards they still need.
- **Bottom line:** your Units on the left (Temenos or Apollyon Units), then each character's name, how many cards they hold, their data bar for the floor they're on and how much of the zone's matter they have (Alabaster in Temenos, Murky in Apollyon, counted across all their bags), and your own matter on the right. The data bar is read from the game's own bar (about an eighth per kill; it empties again when the card drops).
- **Double-click** the bar, or click [+] / [-], to switch to the full grid and back. The full grid has the card icons, a row per character with their matter, your Units and matter under the title, bigger monsters, the coffer when there's a chest to open, and a zoomed-in map of your floor down the left side (`//ls minimap` turns it off). It opens centred where the compact bar was.
- The bar stays up through menus, so you can still see it while picking a floor at a teleport.
- **Chest time:** once every character has every card, or while you hold an unused Temenos / Apollyon Code, the bar pulses gold and the Temenos Coffer appears next to the Central squares, rumbling, with "All cards", "Code" or "Code + cards" above it. When you open the real chest its lid swings open ("Opened!") (`//ls demo full` / `demo code` / `demo open` show it).
- An animated Aern and Ultima in the Temenos corners, a Spheroid and Omega in Apollyon, rendered from the game's own models (`//ls monsters` turns them off).

Card counts: Temenos North, West and East F1-4, Central F1-3; Apollyon NW 1-5, SW 1-4, NE 1-5, SE 1-4. `//ls floors <part> <n>` changes them.

![The full grid](../../previews/limbusscout_fullgrid2.gif)

![The full grid with the Code ticks](../../previews/limbusscout_fullgrid_codes.png)

## The floor map (`//ls map`)

![The map](../../previews/limbusscout_map_walk.gif)

`//ls map` opens a map of the floor you're on, using the community maps by Remapster from BG Wiki. It follows you as you move between floors (every Temenos tower floor, Central F1-3 and B1, the entrance, both Apollyon entrances, and each Apollyon floor on its own, zoomed onto its island).

- **Teleports** pulse in gold, labelled with where they lead (like "-> F3"): that's the one to use. Grey rings mark where you arrive, which you can't use again. On Central, where the map doesn't draw the teleports, the ones found in game come marked. **[+ Teleport]** lets you add your own marker (click it again to remove it).
- **Zoom:** scroll over the map, or click [-] / [+]. **Hold the right button** and drag to move around it (on a map showing the whole floor this zooms in first). A zoomed map keeps you in view; **[o]** (or `//ls map center`) puts the picture back on you after you've moved it.
- **You and your party** show as dots with your names once a floor is lined up, each with a small arrow pointing the way they face. Party members still on another floor are left off until they arrive. Every Temenos and Apollyon floor comes lined up already. Apollyon has no in-game map, and the BG Wiki drawings place each floor's island where it fits on the page, each at its own size and angle, so every Apollyon floor was lined up from positions taken in game. Tower floors also line themselves up as you go through them (each teleport up gives the pad you left from and the spot you landed on). For any other floor, click Set my spot, then click where you're standing (standing on a teleport pad and clicking the pad lines it up exactly) (the first floor of each kind needs two spots 20+ yalms apart). Line-ups are saved in `data/map_cal.lua` and shared by all your windows.
- The map knows which floor you're on from the game and from where you stand (in the lobby the game stops naming the floor, so it goes by your position). Apollyon only names the wing, so there it also counts your teleports up from F1.
- **The ???** shows as a pulsing purple ring once LimbusScout has seen it (the monster that drops one is marked too), and stays after you walk away, until it's opened. Within 60 yalms a dotted line leads from you to it. The mini map shows it too.
- **The Central chest** is marked at the top of each tower, and **[+ Dead end]** marks a dead end (suggested ones show faint until you check them).
- **[<] [>]** look at another floor. If the game names a floor the map doesn't know yet, pick it once with [<] [>] and it's remembered.
- Drag it anywhere, Ctrl + scroll to resize, Esc closes it once you've clicked on it (click anywhere else and Esc goes back to the game). `//ls map demo` shows it with made-up party members.

## Where the ??? is (`//ls spot`, `//ls reports`, `//ls post`, `//ls portal`)

A small box under the bar says where this zone's ??? is and how long ago it was reported ("??? Spot: West F4 (5h Ago)"). It comes from:

- **You:** when any of your characters sees a ??? you can target, it's noted by itself.
- **FFXIAH:** LimbusScout reads the newest page of the community ??? threads ([Temenos](https://www.ffxiah.com/forum/topic/58531/temenos-locations), [Apollyon](https://www.ffxiah.com/forum/topic/58489/apollyon-locations)) and shows the newest report for your server. `//ls reports` reads it now and lists the newest ones; `//ls reports open` opens the thread.
- **Typing it in:** `//ls spot west 4 by the chest`.

It stays until every character you have in the zone has had the ???, with this week's Code or without (it still gives each one 3,000 Units), or for 3 days, about how long a ??? lasts. `//ls spot clear` clears it, `//ls spot off` / `on` turns the box, and the reading, off or on.

**No ??? known, or you just found it?** The box turns into a link: click it to open your server's ??? page on [Vana Portal](https://vana-portal.com/limbus) (by Meliora), where players report them. `//ls portal` opens it too. LimbusScout only opens the page: it doesn't read it or send it anything.

`//ls post` writes the ??? you just saw as a post for the FFXIAH thread (server, floor, where it is from the exit teleport, coordinates, your time and time zone), copies it to your clipboard and opens the thread in your browser, for you to paste and post under your own account.

Reading the thread is a plain read of a public page over HTTPS: nothing is sent to Square Enix, no character or server name is sent, posts only ever show as plain text (nothing is run, Windower text codes are stripped), it reads at most every 20 minutes, from one window only and never while you're fighting, and it never posts or touches your FFXIAH account. Windower waits for the page, so you may see a short pause a few seconds after you arrive.

## In-game line to the ??? (`//ls tline`)

When a ??? is within 50 yalms, a purple line runs from your character to it in the game world, so you can follow it straight there. It goes away once you've had the ??? or you move off, and doesn't show while the finder is off (`//ls off`); the dotted line on the map follows the same rule. `//ls tline` turns it on or off. It's drawn with the renderer from TargetLines by MogSafe, bundled with LimbusScout, so you don't need TargetLines loaded (see Credits).

## Auto-disengage (`//ls disengage`)

Off by default. When it's on, once the last of your characters gets the card for the floor you're on, each window stops attacking (`/attack off`) and says so in chat, and keeps stopping it for 30 seconds if it engages again. After that you can still fight on a floor everyone has finished. It checks every tenth of a second, and works in Apollyon too (where the floor comes from the map). Each window sends a new card to the others the moment it lands, even from the background, and a card that only blinks out while the game resends everyone's items (as it does when you arrive on a floor) doesn't count.

## The 5k chest (`//ls bonus`)

Each character has one bonus chest per zone (one tower in Temenos, one sector in Apollyon) that gives 5,000 Units and better matter. A chest that gave 3,000 rules its tower out; a 5,000 one moves the bonus chest. `//ls bonus` says where each character's can still be; the full grid shows it per character.

## Units and caps

Your Units show on the bar, and both zones' Units and matter in the full grid. `//ls cap <temenos> <apollyon>` sets your caps from Currencies 2 (shown as "39,750 / 63,000"); each chest you open adds 3,000 by itself, and the game's own messages keep them right.

- **At the cap:** Units pulse red with CAP beside them, and beside any of your characters who are full; amber when another 3,000 won't fit.
- **The weekly reset:** a small clock counts down to it (Monday 00:00 JST).
- **A new matter:** when a character gets one, a green +1 floats up from their number.

## The ??? card

When a ??? loads near you, a card shows the distance and direction. Its border and glow pulse gold, faster the closer you get.

- The bottom line lists who still needs this week's Temenos / Apollyon Code. A character is marked when the Code lands in their bags, and stays marked after using it on the chest, until the weekly reset (conquest tally, Monday 00:00 JST).
- A ??? still gives each character 3,000 Units when they already have the Code, so the card stays until every character you have there has had it, and lists who's left.
- Within 20 yalms and not fighting, it puts your cursor on the ??? once (not for a character who already has this week's Code).
- `//ls go` runs you to it in a straight line and stops when you arrive or get stuck.
- **Auto-touch** (off by default, `//ls touch` turns it on): when a character stands close to the ???, it touches it for them, for the Code or its 3,000 Units, walking the last few yalms first (`//ls touch walk <yalms>`, default 10; 0 only touches when already in reach). Only when that character is free: not fighting, not in a menu or event, and standing still. Your windows take turns, never two at once, with 3 tries per ???. W A S D, the arrows or the number pad stop it.

It only sees a ??? once the game has loaded it near you. It doesn't scan the zone or ask the server for anything.

## Commands (`//ls` or `//limbusscout`)

| Command | What it does |
|---|---|
| `//ls` | status |
| `//ls on` / `off` | turn the ??? finder on or off |
| `//ls go` / `stop` | run to the nearest ??? / stop running |
| `//ls target` | put your cursor on the nearest ??? |
| `//ls auto` | auto-target when close, on/off |
| `//ls range <yalms>` | auto-target distance (default 20) |
| `//ls box` | show/hide the ??? card |
| `//ls test` | show the ??? card for 10 seconds, to place it |
| `//ls main` | only this character shows the bar, card and alerts; `//ls main <name>` picks another, `//ls main all` shows them everywhere |
| `//ls map` / `map demo` / `map center` / `map reset [all]` | the floor map / with made-up party members / picture back on you / forget this floor's line-up (or all of them) |
| `//ls disengage` | auto-disengage on/off (stop attacking once everyone has this floor's card) |
| `//ls tline` | in-game line to a ??? within 50 yalms, on/off |
| `//ls spot` / `spot west 4 by the chest` / `spot clear` / `off` / `on` | where the ??? is / note one yourself / clear it / hide or show the box |
| `//ls reports` / `reports open` | the newest FFXIAH ??? reports for your server / open the thread |
| `//ls portal` | open your server's ??? page on Vana Portal, to report one |
| `//ls post` | write the ??? you saw as a post for the FFXIAH thread (copied, thread opened) |
| `//ls bonus` / `bonus <part> 3\|5` / `bonus reset` | where each character's 5k chest can be / note a chest by hand / start over |
| `//ls cap <t> <a>` | your Temenos / Apollyon Units caps |
| `//ls show` / `hide` / `show auto` | show or hide the bar and card in this window only, whoever is `//ls main` / follow `//ls main` again |
| `//ls pos` | write where you stand to chat and `data/pos.txt` (for lining up maps) |
| `//ls code` | who has this week's Code; `//ls code reset` clears this character's mark |
| `//ls bar` | show/hide the data bar |
| `//ls bar size <n>` / `bar reset` | bar size for the layout you're on / put it back in the middle |
| `//ls layout across` / `down` | lay the bar out across or down (or right-click the bar) |
| `//ls names full` / `short` | full or short names on the bar (or right-click the bar) |
| `//ls touch` / `touch walk <yalms>` | auto-touch the ??? on/off (off by default) / how far it walks up to it first |
| `//ls theme <name>` / `next` / `prev` | colour theme (31 themes) |
| `//ls floors <part> <n>` | cards per part: north west east central nw sw ne se |
| `//ls minimap` | the mini map in the full grid on/off |
| `//ls monsters` | corner monsters on/off |
| `//ls progress` | progress bars on/off |
| `//ls demo` / `demo full` / `demo code` / `demo open` | made-up characters and cards (or everyone complete, holding a Code, or the chest opening), for testing and screenshots |
| `//ls scan` / `debug` / `record` | troubleshooting: list nearby objects, log `?` names, record game messages |

Drag the bar and the card anytime; hold Ctrl and scroll over them to resize. Right-click the bar for its layout and name choices.

## Safety

It only reads what the game already sends you: your bags, the things loaded around you, and the Limbus data bar. For Units, the window showing the bar asks the game for your second currency page once a minute in Limbus, the same request the game makes when you open Currencies 2. The bar and the card are display only. Auto-target and `//ls target` only move your cursor inside your own game client, like clicking the ??? yourself. `//ls go` is Windower's normal run command, the same as holding a direction key, and only runs when you type it. Auto-disengage (off unless you turn it on) types `/attack off` for you, the same as typing it yourself. Auto-touch (off unless you turn it on) sends the same request the game sends when you click the ??? to check it, and walks with Windower's normal run command. The in-game line is drawn on your own screen by the bundled TargetLines renderer, which draws over the game's picture like TargetLines does; it sends nothing to the server. As with any Windower addon, third-party tools are against SE's terms in general.

Settings are saved per character (`data/settings_<name>.xml`), and the windows talk only through Windower's own messages on your PC.

## Credits

`icon_extractor.lua` by Rubenator reads the card icons from your game files (they're saved in `icons/items` the first time). Floor and sector lists from BG Wiki. Floor maps by Remapster (remapster.com), from BG Wiki. The in-game line to the ??? uses the renderer from TargetLines by MogSafe (MIT License), which includes SceneHook by Broguypal (BSD 3-Clause License); it's bundled unmodified as `libs/_TargetLines.dll`, and their licences are in `TargetLines_LICENSE.md`. Thank you both.

## Drawn On The Graphics Card

Its window is drawn on the graphics card by Easel, which comes with the addon (`easel.lua` and `libs/v11-easel.dll`). There's nothing to set up, and if it can't start, Windower draws the addon as before.

* `//easel off limbusscout` goes back to Windower's drawing, `//easel on limbusscout` turns it on again.
* If Windows says `v11-easel.dll` is in use when you unzip an update, choose Skip: it's the same file.

Source: the `easel` branch of github.com/Draylo-Azure/FFXI-Windower-Addons. Its hook in the game's frame is from [nui](https://github.com/jintawk/nui) by jintawk (BSD 3-Clause, see `libs/LICENSE_nui.txt`).
