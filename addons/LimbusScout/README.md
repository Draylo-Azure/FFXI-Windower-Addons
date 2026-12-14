# LimbusScout

A helper for the new Limbus (Temenos and Apollyon): which floor data cards each of your characters has, how far along each one is on the current floor's data bar, and where the ??? is, with who still needs this week's Code from it.

Load it on every character you bring in. Each window reports its own cards, Code and data bar to the others. If you only want to see it on one character, type `//ls main` there: the other windows hide the bar, the card and the alerts, and keep reporting in the background.

## The data card bar

A compact two-line bar shows up in Temenos and Apollyon.

- **Top line:** how many more times you may collect data this week (like 3/5, from the Operator's "You may collect data 3 more times" after a chest; 5/5 again after the weekly reset), the zone, how many cards everyone has (like 5/15), and one small square per card, grouped by tower or sector (N W E C in Temenos, NW SW NE SE in Apollyon). Gold means everyone has it, green means most, dark green means some, and dim means nobody yet.
- **Point at a square** to see who's missing it ("West F2: missing Cairn, Faro"), or at a character for their full name, cards held, data bar and the cards they still need.
- **Bottom line:** each character's short name, how many cards they hold, and their data bar for the floor they're on, read from the game's own bar (about an eighth per kill; it empties again when the card drops).
- **Double-click** the bar, or click [+] / [-], to switch to the full grid with the card icons and a row per character, and back.
- **Chest time:** once every character has every card, or while you hold an unused Temenos / Apollyon Code, the bar pulses gold and the Temenos Coffer appears next to the Central squares, rumbling, with "All cards", "Code" or "Code + cards" above it. When you open the real chest its lid swings open ("Opened!") (`//ls demo full` / `demo code` / `demo open` show it).
- An animated Aern and Ultima in the Temenos corners, a Spheroid and Omega in Apollyon, rendered from the game's own models (`//ls monsters` turns them off).

Card counts: Temenos North, West and East F1-4, Central F1-3; Apollyon NW 1-5, SW 1-4, NE 1-5, SE 1-4. `//ls floors <part> <n>` changes them.

## The ??? card

When a ??? loads near you, a card shows the distance and direction. Its border and glow pulse gold, faster the closer you get.

- The bottom line lists who still needs this week's Temenos / Apollyon Code. A character is marked when the Code lands in their bags, and stays marked after using it on the chest, until the weekly reset (conquest tally, Sunday 00:00 JST).
- Once everyone has it, the card doesn't show at all: you just get one chat line saying the ??? is nearby and everyone already has this week's Code.
- Within 20 yalms and not fighting, it puts your cursor on the ??? once (not for a character who already has this week's Code).
- `//ls go` runs you to it in a straight line and stops when you arrive or get stuck.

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
| `//ls code` | who has this week's Code; `//ls code reset` clears this character's mark |
| `//ls bar` | show/hide the data bar |
| `//ls bar size <n>` / `bar reset` | bar size / put it back in the middle |
| `//ls theme <name>` / `next` / `prev` | colour theme (31 themes) |
| `//ls floors <part> <n>` | cards per part: north west east central nw sw ne se |
| `//ls monsters` | corner monsters on/off |
| `//ls progress` | progress bars on/off |
| `//ls demo` / `demo full` / `demo code` / `demo open` | made-up characters and cards (or everyone complete, holding a Code, or the chest opening), for testing and screenshots |
| `//ls scan` / `debug` / `record` | troubleshooting: list nearby objects, log `?` names, record game messages |

Drag the bar and the card anytime; hold Ctrl and scroll over them to resize.

## Safety

It only reads what the game already sends you: your bags, the things loaded around you, and the Limbus data bar. The bar and the card are display only. Auto-target and `//ls target` only move your cursor inside your own game client, like clicking the ??? yourself. `//ls go` is Windower's normal run command, the same as holding a direction key, and only runs when you type it. As with any Windower addon, third-party tools are against SE's terms in general.

Settings are saved per character (`data/settings_<name>.xml`), and the windows talk only through Windower's own messages on your PC.

## Credits

`icon_extractor.lua` by Rubenator reads the card icons from your game files (they're saved in `icons/items` the first time). Floor and sector lists from BG Wiki.
