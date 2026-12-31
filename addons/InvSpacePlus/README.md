# InvSpacePlus

A reworked **InvSpace** (original by Kenshi). It shows how full your bags are, plus your gil and any currencies you pick, in a bordered panel you can move and resize. It can also open any of your logged-in characters' bags in a window, where you can drop, move, sort and toss junk from them.

![Switching between characters and bags](../../previews/invspaceplus_switch.gif)

![Right-click an item: junk, protect, or move some of it to another bag](../../previews/invspaceplus_move.gif)

![All 31 themes](../../previews/invspaceplus_themes.png)

## What's new over InvSpace
- A panel with a border, and each bag, gil and currency in its own bordered box with an icon
- A fill bar in each box shows how full the bag is (`full`, `thin` or `off`)
- Box borders can take the bag's colour: green (room), orange (nearly full), red (full)
- A full bag's border pulses
- **Right-click the panel** (or `//isp menu`) for a menu: tick bags, boxes, alert options and currencies on or off, or copy the settings to your other characters. Drag the menu by its title bar or any empty spot to move it (it remembers where you leave it), and Ctrl + mouse wheel over it to resize it. Close it with its X, by right-clicking again, by clicking elsewhere or with Esc
- A **"Carried"** box adds up the free slots in every bag you carry (inventory, satchel, sack, case, wardrobes)
- **Alert** when a bag fills up: a red chat line and/or a chime. Inventory only by default
- **Auto-hide**: the panel only shows while a bag is nearly full
- **Currency boxes** next to gil (sparks, accolades, bayld, any currency in the game's menus). Sparks and accolades turn orange near the 99,999 cap and red at it
- **Double-click Gil** (or a currency box) for a window listing every currency with its total, 20 to a page, with a **search** (click Search and type; Enter keeps it, Esc clears it). The ones at 0 are hidden unless you untick that (a search shows them all). Each has two ticks: **under Gil** puts it in the panel as before, **own box** gives it a box of its own that you can drag anywhere and resize with Ctrl + mouse wheel. Double-click an own box to bring the window back. **Hover over a currency** (in the panel, an own box or the window) for the game's own help text from its Currencies menus, read from your game files (`ROM/165/75.DAT`). **Right-click a currency** (under Gil or in its own box) to remove it, move it to the other place, show it in both, or put its size back to the panel's
- **Same on all my characters** (a tick at the bottom of the currencies window): every character shows the same currencies, under Gil and in own boxes, with the boxes in the same place and size. A change on any character reaches the others

![The currencies window](../../previews/invspaceplus_currency_window.gif)

- **Other characters' inventory**: a strip of small boxes above the panel, one per character you have logged in (`Al 12` = a character whose name starts with Al, 12 free), coloured green, orange or red like the bags. Turn it on for one character (`//isp others` or the right-click menu), or for all of them at once (`//isp others all on|off`, or the menu's "...for all characters" lines). Each character's strip shows everyone except itself. Each game window tells the others its own inventory count through Windower's IPC messages (local to your PC, no shared file); a character drops off the strip when it logs out or isn't heard from for a minute. Demo mode shows made-up names
- **A leaner look**, each its own switch in the right-click menu and on top of any theme: no **names** beside the icons (`//isp names`; a wardrobe keeps its number), no green, orange and red **colors** by how full a bag is (`//isp colors`), and **no frames or padding** at all, just the icons and numbers (`//isp bare`).
- **Item Box**: the items you choose, in a small box of their own. Each shows its icon with how many you have on it, and beside it the places they're in (a bag's icon and the number there: every bag, the Mog House ones too, and Storage Slips). Hover one for the full list on every character.
  - Add items from the bag window (right-click one: **Show In The Item Box**), from the box itself (right-click it: **Add An Item...**, then type part of a name), or with `//isp items add <item>`.
  - Drag it anywhere, Ctrl + mouse wheel over it to resize. Right-click for its options: icons only or with the bags, count every character, only what is carried, how many in a row, and for each item a number at which it turns orange (red at none).
  - It counts **item types** too, as one number: Food, Reraise Items, Potions, Ethers, Elixirs, Status Cures, Sneak And Invisible, Ninja Tools, Toolbags, Quick Draw Cards, Arrows, Bolts, Bullets, Crystals and Clusters. Right-click the box: **Add An Item Type...**, or `//isp items add food`. Hover one to see which items you have of it.
  - **Own Settings For Each Job**: each main job keeps its own items, place, size and options, and the box changes with your job. A job's first time starts as a copy of what you had; **Copy From Another Job...** fills one from another; the box can be hidden on some jobs only.
- Gil changes show for a few seconds as +/- in the gil box
- All 8 wardrobes, optionally combined into one "Wardrobes" box
- Bags you haven't unlocked are left out
- Drag the panel any time; **Ctrl + mouse wheel** over it resizes it
- 31 colour themes (`//isp theme <name>`, `theme next`, `theme prev`), shared with AutoWS and EquipViewerPlus
- **Fonts**: Consolas (the usual one), Arial, Segoe UI, Trebuchet MS, Calibri, Tahoma or Verdana. Settings menu: **Font**, or `//isp font <name>`. The list can put your choice on all your characters.
- **Settings** button at the top right of the bag window: the same menu as right-clicking the panel.
- The bag window's buttons have a background and a border; **Button Frames In The Bag Window** in the settings menu turns them off.
- Settings are saved per character (`data/<name>.lua`), so several game windows never share a file
- `//isp demo` fills the panel with made-up numbers for testing and screenshots

On first load, each character copies its position and bag choices from the stock InvSpace. InvSpacePlus then unloads the stock InvSpace so the two don't draw on top of each other.

## Another character's bags
Click a box in the other-characters strip (e.g. `Ty`) to open that character's **inventory**. Right-click the box to pick **Inventory, Satchel, Sack or Case** (or use the tabs at the top of the window). Wardrobes are off by default: turn on **Wardrobes tab in the bag window** in the right-click menu (or `//isp wardrobes on`) for a **Wardrobes (N)** tab, N being how many that character has unlocked. Click it to pick one (each shows its count). Wardrobes then work like the other bags: view, drop, Move to: and Toss junk. While that character is in a Mog House, its **Safe, Safe 2, Storage and Locker** appear too (tabs, right-click list and Move to:); within 6 yalms of a **Nomad Moogle** (Selbina, Mhaura, Rabao, Kazham, Norg, Tavnazian Safehold, Nashmau) the Safe, Safe 2 and Locker appear, not the Storage, just as the game's own menu allows. Anywhere else they're hidden, and a request for them is refused, so nothing is ever sent that the game wouldn't let you do by hand. The window can be dragged, resized with Ctrl + wheel, and closed with its X or Esc.

- Each tab shows how full that bag is (Satchel 45/80, orange when nearly full, red when full), and so does each bag under **Move to:** (with how many slots are free), so you know how much will fit. The window keeps itself up to date: while it shows a bag, that character checks the bag once a second and sends it again when anything changes (an item arrives, is dropped, moved or used).

![How full each bag is, on its tab](../../previews/invspaceplus_tab_counts.png)

![Free space under Move to:](../../previews/invspaceplus_move_space.png)

- Each column of items is a bordered list with the item's icon beside its name. Icons are read from the game's files the first time an item is shown (with Rubenator's `icon_extractor`, as in EquipViewerPlus) and kept in `icons/items/`.
- The blue **Sort** (called **Stack** when the window isn't in the game's Auto sort order) beside the bag's count combines that bag's split stacks (the request the game's Sort sends), sent by that character's own window. The order the game's menu shows items in is kept by your game on your PC, which no addon can change, so the window keeps the same order as the game's menu; use the game's own Sort to re-order both. With **Bag window in the game's Auto sort order** (on by default, or `//isp order game|tracked`) the window lists items the way the game's Sort Auto does: usable items and crystals, then equipment by slot, then everything else, each by item number.
- **Who has this item?** While the game's item menu is open, a small box shows the item under the game's cursor and how many each of your characters has, in which bags (each window counts its own and answers). Drag it anywhere, Ctrl + mouse wheel over it to resize; `//isp hover on|off|reset`.
- **The game's own menu order.** The bag window lists each character's bags the way that character's game menu shows them: the game's Auto sort as it was at the last sort, with what arrived since at the bottom. Whenever a bag's menu is opened in a character's game, that window reads the menu's exact order and uses it.
- **Sort the inventory for real.** In the inventory, **Sort** (click it twice: the first click says what will happen) sorts that character's inventory in its own game, through the game's menu: it closes any open menu, opens Items, picks Sort, Auto, Yes, and closes it again, checking each step by the menu's name and stopping (closing what it opened) if a step doesn't come up. It presses that window's keys, so leave its keyboard alone for a few seconds. The satchel, sack and case still only combine split stacks.
- These three read from the game's memory (never write to it) with a small helper, `libs/_ISPMenu5.dll`; its source is in `src/ISPMenu.cpp`. Without it InvSpacePlus works as before.
- **Double-click** items to mark them (blue); double-click a marked one again to unmark it, or double-click any empty space in the window to unmark everything. **Right-click a marked item** for **Toss N** or **Move to:** (each bag with its free spaces), or Unmark all; right-click any other item for its usual menu. Mark as many as you like, in any of that character's bags: switching bags keeps the marks. While items are marked, **[Drop N]** and **[Move N]** buttons also appear at the bottom left and bottom right. **Drop** drops them all, from every bag, one after another (anything equipped, in use or protected is skipped and stays marked). **Move** opens a list of that character's bags with their free spaces; pick one and they go there one by one. If the bag hasn't room for all of them, it offers to **move as many as fit**. Marks stay until you act on them or unmark them, open another character, or leave it three minutes without a click.

![Marking items in several places, then Move to: Safe 2, with the progress box](../../previews/invspaceplus_marked_move.gif)

![Marking several items, dropping them all, then Undo](../../previews/invspaceplus_multimark_undo.gif)

- The **Wardrobe** tab (before the Recycle Bin) opens a short list: **All wardrobes**, then each unlocked wardrobe (1-8) with its count. The tab then names the one that's open (e.g. **[Wardrobe 3] 60/80**, or **[All wardrobes]**). All wardrobes shows every item in one list, each tagged with its wardrobe (W1-W8). Marks, Drop, Move and the item menu all work there too.
- **Dropped items** collect on a green line at the bottom of the window, newest on the right, each with its icon ("Dropped: Copper Ore x3  Bird Feather x12 ..."). Undo takes the last one off again; the line starts over when you close the window or switch character.
- **Gather it all into one bag** (right-click an item): that character brings every stack of the item into the bag you pick, or into the bag that already holds the most, and the game combines the split stacks there. With several items marked, right-click one and choose **Gather them all into one bag...** to do it for each of them in turn. **Gather here (everyone)** does the same on all your characters.

![Gathering into the bag with the most: each item and where it went](../../previews/invspaceplus_gather_box.png)

- **Storage Slips**: hovering an item says which slip it goes on. Right-click it (or several marked items) and choose **Store on Storage Slip NN** / **Store N on their Storage Slips**. The character needs to be within 6 yalms of a Porter Moogle. The items come into the inventory from the Satchel, Sack and Case, the wardrobes, and the Mog Safe, Storage and Locker where they can be reached (the Mog House, a Nomad Moogle, the Mog Garden); each slip is taken out of its bag, traded with its pieces and put back. Right-click a bag's tab for **Store everything here on Storage Slips** (that bag) or **Store everything in the wardrobes on Storage Slips**, and **Store everything in every bag on Storage Slips** (not the wardrobes). It works in rounds until everything is stored, so a few free inventory slots are enough; a piece already on its slip or a second copy isn't brought over, and anything the moogle won't take goes back to the bag it came from. The Porter Moogle part is `porter.lua`, shared with JobChangePlus (based on PorterPacker by Ivaar).

![Right-click a bag tab: store everything in it, or in every bag, on Storage Slips](../../previews/invspaceplus_slip_tabmenu.png)


![The Slips page: pick a slip and see everything stored on it](../../previews/invspaceplus_slips_page.png)


![The progress box while storing on Storage Slips](../../previews/invspaceplus_slip_progress.png)

- **A box to the left of the window** follows every bigger job: moving or dropping several marked items, gathering several items, tossing junk, gathering on every character, and storing on slips. It lists each item with its icon as it's done, has **Stop** (nothing more is asked for; storing on slips also puts the slip and what came over back), and ends with a summary (**Close**). Storing on Storage Slips, for instance: while it stores, the box lists every piece it's trying, with its icon and slip, ticking each one off as it goes on; **Stop** halts after the current step (the slip and anything brought over go back to their bags), and at the end the box shows what was stored and what wasn't (**Close**). Right-click a tab also has **Highlight what goes on a Storage Slip** (a [slip NN] tag on each), **Mark everything here that goes on a Storage Slip**, **Gather everything here with the rest of it** (each item joins the bag that holds the most of it, stacks combined), and **Store event items (level 1 gear) from every bag**.
- **Sell to an NPC** (right-click an item, or several marked ones: **Sell N to an NPC (~gil)**): only what an NPC buys. Like SellNPC (Ivaar), the sale goes while that character has a shop open; with none open it stands still a moment and talks to the shop's NPC itself, up to 3 times if it doesn't answer (the NPC targeted, else the nearest within 6 yalms). An NPC that opens a menu instead of a shop gets the menu closed, and it says so. Items in the Satchel, Sack or Case come into the inventory first. In Adoulin it puts on the Alliance Shirt +1 for the sale (if it's there) and the old body piece back after. Protected items are never sold.
- **Shops behind a menu**: the Curio Vendor Moogle opens a menu before its shop; the addon answers it for you. For any other NPC like that, open its shop by hand once (without buying anything on the way) and it remembers how, on all your characters.
- **Sell All Marked On Every Character** (right-click a marked item, with marks on more than one character): each character sells its own marked items at the shop NPC it's standing by, all at the same time. One box shows every item under its character, and it isn't done until all of them are. A sale starts with what's in the inventory (that makes room for the rest), tries what didn't go once more, and says how many weren't sold and why.
- **Learn a spell from its scroll** (right-click a scroll, or several marked ones): that character brings the scroll into the inventory and uses it. The menu line says what it will do ("use the scroll", "change support job to WHM and use", "change to WHM and use"; for another character it works that out itself). When a job change is needed it picks a support job change if that's enough, only changes where the game lets you (a Mog House, the Mog Garden, by a Nomad Moogle), and changes back to the jobs you had afterwards. Spells already known are skipped.
- **Open coffers, pouches and cases** (right-click one): **Open All**, **Open Some...** (pick how many), **Open All And Sell To The NPC**, **Open Some And Sell To The NPC...**, or **Open All On Every Character**. That character opens them one at a time with `/item`, waiting for each to really open before the next, and brings more over from the satchel, sack and case (and the Mog House bags where they're open) when the inventory runs out. As things come out, junk-list items are tossed and Sell List items are sold to a shop NPC within 6 yalms (the shop is closed again after); a full inventory is cleared that way and opening goes on; something Rare, or on the watch list (**Watch For It** in an item's right-click list), stops it. At the end a summary box lists everything that came out with its icon, how many, kept / tossed / sold for how much, and the augments of any gear (a capacity cape's bonus, say). **Opening Options...** switches each part on or off, and **Auto-Open** opens chosen items by themselves when they arrive (off until you turn it on).

![Right-click a coffer: open all, some, and sell, or on every character](../../previews/invspaceplus_open_menu.png)

![Opening coffers, then selling what came out](../../previews/invspaceplus_open_coffers.gif)

- **Crystals to the Ephemeral Moogle** (right-click a crystal or cluster, or marked ones, within 6 yalms of an Ephemeral Moogle: by the craft guilds, or in the Mog Garden once it's there): store all of that element, all crystals and clusters, or all on every character. They come from the inventory, satchel, sack and case (and the Mog House bags where they can be used), one element at a time, up to 8 stacks a trade. It keeps at most 5,000 of each element; what doesn't fit stays with you. The moogle's few words after each trade are clicked through for you. HQ crystals aren't taken, and protected ones stay.
- **Sell List** (bottom row, beside the Junk list): items you want to sell to shops. Talking to an NPC doesn't sell them by itself. Three ways: **Sell Here** (bottom right of a bag page, beside the Recycle Bin; shown once something is on the list) sells everything on it from the inventory, satchel, sack and case to the shop NPC within 6 yalms; tick **Sell This List When I Open A Shop** (on the Sell List page or in the right-click menu, or `//isp sellopen on`; off by default) and it goes whenever you open a shop yourself, which then stays open for you; and what comes out of coffers and pouches is sold as you open them by a shop NPC, instead of tossed. Protected items are never sold. Add or remove them from an item's right-click list. Shared between characters with the junk and protect lists.
- **Marks on every character**: each character keeps its own marks. Right-click a marked item: **Toss All Marked On Every Character** (hover it first to see what goes, under each character's name, with icons) or **Add N To The Junk List**.
- **Buying a missing slip**: when storing needs a slip the character doesn't have, it buys it from the Porter Moogle first (1,000 gil; it needs the gil and two free inventory slots). If the moogle ever hands over a different slip than asked, buying stops until the addon is reloaded.
- **Where the slips go**: when a store job ends, every Storage Slip it can reach (inventory, satchel, sack, case, and the Mog House bags where they're open) goes into the sack. To pick another bag, right-click a bag tab and click "Storage Slips go to: ..." (each click picks the next one), or type `//isp slipbag satchel` (also case, inventory, safe, safe2, storage, locker, or off to leave them where they are). The choice of the window that asks is the one used.
- **A full inventory**: a store job first moves a few things that don't go on a slip out of the inventory (into the sack, satchel or case) to make room, and puts them back at the end. Each slip it buys goes straight into the sack.
- **Changed your mind?** In the progress box, double-click an item that's still waiting ("...") to take it off the list: it won't be moved, stored or sold.
- **Lined up to go**: while a job runs (moves, drops, gathers, slips, selling), each item still waiting gets a glowing blue star at the end of its row in the bag window.
- **Slips** (bottom row): what's stored on each of that character's Storage Slips, with icons and names. The slip shown is on the line under the tabs: < and > step through them, a click on its name lists them all.
- The **Recycle Bin** is at the bottom right of the window. Hovering a bag's tab shows how full it is and how many spaces are free (each wardrobe, on the Wardrobe tab).
- **Put in a separate window (to compare)** (right-click a bag's tab, at the bottom): that bag opens in a second window beside the main one, with names, icons and counts, and keeps itself up to date. Double-click to mark items there and right-click for the same menus as the main window (marks in both windows add up), so you can move between the two. Drag it by its title; X closes it.
- Hovering an item shows its full readout: name and Rare/Ex, the game's description with its stats, weapon type, level and jobs, Item Level, slot, stack size, its augments (asked from that character the first time), what an NPC pays, how many there are in all of that character's bags and in which ones (Mog House bags too), and its Storage Slip. A finished job's box closes by itself when you open another bag. The box keeps the last 10 finished jobs: **< Older  Newer >** at its top goes through them, and right-click a tab: **Past jobs** opens it on the last one.
- A list longer than the window (all the wardrobes, a long junk list) shows 80 items at a time; the **mouse wheel** scrolls it down and up a row at a time, and the top line says which part is showing.
- After a drop (or **Toss junk**), a blue **Undo** appears above the message at the bottom left: click it and that character takes everything just dropped back out of its Recycle Bin (into the inventory, while there's room; the Recycle Bin empties when you zone). Items in the satchel, sack or case are moved to the inventory first, then dropped (the inventory needs a free slot). A dropped item goes up in a little puff of smoke, and a tag flies from the smoke into the Recycle Bin tab. A moved item gets an effect too: by default its name whooshes off, a name tag flies up to the bag's tab, sparks swirl round the tab as it lands, the tab flashes and "+12" floats up. Pick another in the menu (Move effect) or with `//isp movefx combo|whoosh|warp|fly|off` (just the whoosh, a swirl over its line, just the fly, or none).

![Moving an item: whoosh, fly to the tab, swirl, +1](../../previews/invspaceplus_move_effect.gif)

- Equipped items, and items on your **protect** list, can't be dropped. Rare/Ex items are marked in red and get a warning when you mark them.
- **Open In BG Wiki** (right-click an item, in the bags, the junk, sell and protected lists, or the Item Box): opens that item's BG Wiki page in your browser. With several items marked, it's the one you right-clicked.
- **Open On FFXIAH**, under it: that item's FFXIAH page in your browser. The addon reads nothing from the site for this.
- **Right-click** an item to add it to (or take it off) the **junk** or **protect** list.
- Under a line in the same right-click list, **Move to:** sends the item to another of that character's bags (Inventory, Satchel, Sack or Case). A move between the satchel, sack and case passes through the inventory, so it needs a free inventory slot. Equipped items can't be moved. For a stack of more than one, the teal **Amount** line moves the whole stack unless you click it and type a number (Enter, or just click a bag; Esc stops typing).
- **Gather here (everyone)**, at the bottom of the same right-click list: every logged-in character moves its own copies of that item into the same kind of bag (e.g. all into their case). Each window only moves its own items, from the bags it can use where it stands; a character that has none stays quiet.
- **Find** (below Refresh, or `//isp find <name>`): type part of an item's name and every character searches all its bags (inventory, satchel, sack, case, Mog House bags, wardrobes) and answers. Results list the item, the count, whose it is and which bag; click one to open that bag. Searching only reads your bags, it sends nothing to the server.
- **Hover** over an item for its description (the game's own text, from Windower's item data). It can be turned off in the menu.
- **Sell prices**: junk items show roughly what an NPC would pay for the stack (`[junk ~36g]`), the Toss junk button adds up the junk in that bag, the Junk list shows the price of each item, and the right-click list shows the price per item. Prices come from LandSandBoat's item table (`sellprices.lua`) and can be a little off in game, hence the `~`.
- **Junk list** and **Protected** (below Refresh) show those lists in the window. Double-click an entry to take it off (an **(Undo)** appears beside the message at the bottom, to put it back); click **+ Add item...** and start typing: matching item names appear below with their icons as you type. Click one to add it, or press Enter for the top one (Esc cancels). The Junk list also has the **Auto-toss** switches, so you can turn it on (and choose inventory only or every carried bag) right there. Both lists also have **Same junk and protect lists on all my characters**: tick it on one character and every logged-in character takes that character's lists, and from then on adding or removing an item on any of them reaches all (sent between your game windows; each saves its own copy). A character that logs in later asks the others and takes their lists if they're newer. Untick it (or `//isp sharelists off`) and each keeps the lists it has. While you type there, the game doesn't see the keys. A bag tab goes back to the bag.
- **Toss junk** (double-click, then double-click again) drops every junk item from that character's inventory, satchel, sack and case, one at a time; also from its safe, safe 2, locker and storage where those can be used (Mog House; next to a Nomad Moogle without the storage).
- **Auto-toss junk** (off by default; right-click menu or `//isp autotoss on`): junk that *arrives* is dropped by itself, with a chat line saying what went and roughly what it was worth. Only new arrivals count: what you already hold is never touched, and moving items between your own bags doesn't count as arriving. Protected items and Rare/Ex items are never auto-tossed, even if they're on the junk list. Inventory only by default; `//isp autotoss all` (or "...from every carried bag") also watches the satchel, sack, case and unlocked wardrobes. It waits a few seconds after zoning or logging in while the game loads your bags. Each character's window only handles that character's own items. If the Treasury addon's auto-drop is on for that character, turning auto-toss on turns Treasury's off (with a chat line), so the two don't drop the same items; it checks again each time you log in.
- **Recycle Bin** tab: shows what that character dropped (the game keeps the last ten kinds of item until you zone or log out). Double-click an item, or right-click it and pick **Take out**, to put it back in the inventory. Nothing can be put in (only dropping does that, as in the game). InvSpacePlus only does what it has seen the game do: the first time, take any item out once from the game's own Recycle Bin menu (Items, Switch, Recycle Bin) and InvSpacePlus notes how; until then Take out is refused with a message saying so. Find searches the Recycle Bin too.
- Dropped items go to the game's Recycle Bin, where they can be taken back until you zone or log out.
- Only the owner's game window ever touches its items: the window you click in asks, and the owner checks the item is still in that slot, not equipped and not protected, then drops it with the same requests the game's menus send. In demo mode nothing is dropped.
- `//isp anon` (or "Hide names (for videos)" in the right-click menu) swaps every character name shown, in the strip, the window, pop-ups and chat, for a made-up one, so you can record or screenshot your real bags. `//isp demo` makes up the items too.
- **Double-click your own Inventory, Satchel, Sack or Case box** on the panel to open the same window for your own bags (the Carried box opens your inventory).
- `//isp view <name|me> [bag]` opens the window by command, including for the character you're on.

## Icons and sound
The icons are in `icons/` (32×32 PNG). Replace any of them with your own picture under the same name. A currency uses `icons/<name>.png` if that file exists (e.g. `sparks.png`, `accolades.png`, `bayld.png`); otherwise it uses `currency.png`. The alert chime is `sounds/full.wav`.

## Currencies
The game only sends currency totals when you open its Currencies menu. InvSpacePlus asks for them the same way (the request the menu itself sends) when you log in, after each zone, and when you add a currency or type `//isp currency refresh`. It only asks for a menu's data when you show a currency from that menu (the all-currencies window asks for both). Opening the Currencies menu in game also updates the boxes.

## Commands (`//isp` or `//invspaceplus`)
| Command | What it does |
|---|---|
| `menu` | Open or close the right-click menu |
| `bag <name\|all\|wardrobes> [on\|off]` | Show or hide a bag (`inv`, `satchel`, `w3`, `wardrobe 5`, `safe2`, `locker`...) |
| `bags` | List shown and hidden bags |
| `combine` | Show all wardrobes in one box |
| `total` | The "Carried" box |
| `currency add <name>` / `remove <name>` / `find <text>` / `list` / `refresh` | Currency boxes |
| `currency` / `currency box <name>` | The all-currencies window / a currency in its own box, on or off |
| `movefx [combo, whoosh, warp, fly or off]` | The effect when you move an item from the bag window |
| `alert <off\|chat\|sound\|both>` / `alert bags <inventory\|carried\|all>` / `alert at <full\|warn>` / `alert test` | Full-bag alert |
| `view <name\|me> [inventory\|satchel\|sack\|case]` | Open a character's bag window |
| `junk add\|remove\|list <item>` / `protect add\|remove\|list <item>` | The junk and protect lists (item name or ID) |
| `find <part of a name>` | Search every character's bags for an item |
| `autotoss [on\|off\|inventory\|all]` | Drop junk as it arrives (inventory only, or every carried bag) |
| `sellopen [on\|off]` | Sell the Sell List whenever you open a shop (off by default) |
| `sharelists [on\|off]` | The same junk and protect lists on all your characters |
| `wardrobes [on\|off]` | The Wardrobes tab in the bag window |
| `others [on\|off\|free\|used]` / `others all [on\|off]` | Your other characters' inventory above the panel, as free slots or used/max |
| `items [on\|off]`, `items add\|remove <item>`, `items types`, `items list`, `items jobs [on\|off]`, `items size <18-90>` | The Item Box: items you choose, how many and in which bags |
| `names`, `colors`, `bare` `[on\|off]` | Names beside the icons; colors by how full a bag is; no frames or padding |
| `autohide` | Only show the panel while a bag has `warn` free slots or fewer |
| `theme <name>` / `icons` | Colour theme; icons on or off |
| `border [on\|off]` / `border <r> <g> <b> [a]` / `border width <1-8>` | Panel border |
| `boxes <off\|on\|status>` / `boxes width <1-4>` / `boxes alpha <0-255>` | Borders around each box |
| `bar <full\|thin\|off>` / `bar alpha <0-255>` | Fill bar |
| `bg <r> <g> <b> [a]` / `cells [on\|off]` / `cells <r> <g> <b> [a]` | Panel and box backgrounds |
| `numbers <both\|used\|free>` | `45/80 → 35`, `45/80` or `35 free` |
| `warn <0-40>` | Orange at this many free slots or fewer (default 10) |
| `font <name>` / `size <14-60>` / `pad` / `gap` / `pos <x> <y>` | Look and placement |
| `gil` / `gildelta` / `pulse` / `lock` / `hidelocked` / `hideonzone` / `hideoncutscene` | Toggles |
| `slipbag <bag>` | Where Storage Slips go after storing: sack (default), satchel, case, inventory, safe, safe2, storage, locker, or off |
| `retire` / `retire undo` / `retire no` | Unload the old InvSpace and rename its folder to InvSpaceOLD, so it can't be loaded by mistake (`undo` puts it back, `no` stops the question) |
| `show` / `hide` / `demo` / `reset` / `sync` | `sync` copies all of this character's settings, position included, to your other characters. A character that isn't logged in picks it up when it next loads. AddonManager's `//adm sync invspaceplus` runs the same thing |

## Credits
InvSpace by Kenshi. `icon_extractor` by Rubenator. Sell prices from LandSandBoat's item table (https://github.com/LandSandBoat/server).

## Drawn On The Graphics Card

Its window is drawn on the graphics card by Easel, which comes with the addon (`easel.lua` and `libs/v11-easel.dll`). There's nothing to set up, and if it can't start, Windower draws the addon as before.

* `//easel off invspaceplus` goes back to Windower's drawing, `//easel on invspaceplus` turns it on again.
* If Windows says `v11-easel.dll` is in use when you unzip an update, choose Skip: it's the same file.

Source: the `easel` branch of github.com/Draylo-Azure/FFXI-Windower-Addons. Its hook in the game's frame is from [nui](https://github.com/jintawk/nui) by jintawk (BSD 3-Clause, see `libs/LICENSE_nui.txt`).
