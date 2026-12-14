# Skillchains (Draylo edition)

![Skillchains](../../previews/skillchains.gif)

Shows which weapon skill, spell or pet ability continues or closes the current skillchain, with a timer, the step number and the magic burst elements. This version keeps everything from Ivaar's original and Nsane's Prema/Aeonic additions, and adds:

- **Styled box**: gradient background, border and header band in the skillchain's colour, and a timer bar.
- **Property icons** next to every weapon skill, plus the game's own weapon skill menu icons.
- **Skillchain effects** animated behind the box. Each skillchain has its own loop: Liquefaction burns, Scission throws up rock pillars, Distortion's water freezes into ice spikes and shatters, Light and Darkness get Holy and Nether Blast rune circles, and so on. Lv.3 and Lv.4 chains are bigger.
- **Two effect styles**: `elements` (the full effects) or `simple` (lighter rings and pulses).
- **Blue magic tests**: try any blue magic spell as the opener or the closer.
- **Short names in tests**: `frag`, `grav`, `trans`, `dist` and so on.
- **Setting profiles** that you can save once and load on every character.
- **Multibox safe**: every character has its own settings file, so several windows loading at once don't clash.

## Install

Unzip into `Windower/addons/` so you end up with `Windower/addons/Skillchains/Skillchains.lua`, then `//lua load skillchains`. Use `//sc move` to show the box and drag it into place.

## Commands

| Command | What it does |
|---|---|
| `//sc test <ws or spell>` | Pretend you just used it, e.g. `//sc test savage` |
| `//sc test <skillchain>` | Pretend a skillchain just happened, e.g. `//sc test frag` |
| `//sc test <ws> <skillchain>` | Both, e.g. `//sc test {Savage Blade} {Fragmentation}` |
| `//sc test spell <name> [skillchain]` | Only look at blue magic, e.g. `//sc test spell {Sinker Drill} dist` |
| `//sc test spell` | List the blue magic you have set that has skillchain properties |
| `//sc fx on` / `off` | Show or hide the effects |
| `//sc fx elements` / `simple` | Full effects or the lighter style |
| `//sc fx size <n>` · `width <n>` · `height <n>` | Resize the effect (1 = default) |
| `//sc fx bigger` / `smaller` · `//sc fx reset` | Nudge the size, or go back to defaults |
| `//sc theme` | Styled box on or off |
| `//sc icons` | Property icons on or off |
| `//sc profile save <name> [all]` | Save this character's settings as a profile (`all` also loads it on your other characters) |
| `//sc profile load <name> [all]` | Load a profile here, or on every character |
| `//sc profile list` · `delete <name>` | Manage profiles |
| `//sc size <8-30>` | Text size (or hold Ctrl and scroll over the box); the icons, background and theme follow it |
| `//sc center` | Put the box back in the middle of the screen (if it ended up off screen) |
| `//sc move` · `//sc colors` · `//sc aeonic` | As in the original |
| `//sc burst` · `weapon` · `spell` · `pet` · `props` · `step` · `timer` | Toggle each part of the list |

Short skillchain names work anywhere a skillchain is expected: any start of the name with at least 3 letters that only matches one skillchain.

Profiles keep everything except where the box sits, so each window can keep its own position. Loading with `all` reaches every character that has Skillchains loaded.

## Notes

- **Effect images:** the effect frames were rendered from FFXI's own effect files (skillchain animations, Holy, Holy II, Divine Judgment, Nether Blast and several monster attacks). They are Square Enix's artwork and are included so the addon works straight away.
- **Settings:** stored per character in `data/settings_<name>.xml`. If you used an older version, your old `data/settings.xml` is copied over the first time each character loads.
- **Size:** the effect frames make this addon bigger than most (about 45 MB). `//sc fx off` turns them off if you don't want them.

## Credits

- **Ivaar**: original author (BSD 3-Clause, see the top of `Skillchains.lua`)
- **Nsane**: additional features (Prema and Aeonic weapon detection, and more)
- **Rubenator**: `icon_extractor.lua` (BSD 3-Clause)
- **Draylo**: styled box, icons, effects, blue magic tests, profiles and per-character settings
