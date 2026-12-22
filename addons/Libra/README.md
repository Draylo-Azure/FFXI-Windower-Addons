# Libra (//libra)

Your target, big and clear. A target display for Windower 4 with FocusTarget's look and the target parts of Bars, plus hit effects that match the attack.

## What it shows
- The target's name, big, in its claim colour, with its HP and distance
- Under it: what it's doing (casting, readying a TP move, using an item) and on whom, or who it's fighting when it's idle
- The debuffs on it (yours, your party's and other players') with icons and time left
- Each HP chunk with its number, and optionally what took it: `-12,345 (SB)`
- A bar for your own actions (your casts filling up with their cast time, your weapon skills and abilities, and what they did) and a smaller bar for your sub target (`<st>`)
- Your buffs and your party's buffs
- An aggro list: every monster on you, your party or alliance, with who it's on in brackets
- Monsters' jobs in Dynamis - Divergence
- Optional HP bars over party members, yourself and monsters (see below)

## Hit effects and moments
The piece of HP a hit takes comes off the bar in a way that matches the attack: spells by element, weapon skills and melee by damage type (slash, blunt, pierce), skillchains by property, Meteor and Comet, drains, breath attacks, ultimate weapons, and Blue Magic. Short pop-ups show Resist, Miss, Evade, Parry, Block, Counter, Stoneskin, Phalanx, an enfeeble landing, No Effect, Cure, Song and the Killing Blow. Seven HP bar styles: Classic, Crystals, Breaking Cells, Damage Trail, Gold Frame, Ring and Low-HP Pulse. All of it can be changed or turned off in `//libra setup`.

The animated effects come packed in `fx_pack.bin` and `fx_pack_2.bin`. The first time Libra loads it unpacks them into `fx/` (one game window does it, a little each frame), so the effects show up after a few seconds.

## Fonts
The Font tab in `//libra setup` shows 18 fonts as tiles, each name written in its own font, with a sample at the top that changes to whichever font you point at. Game-Style (Trebuchet) is the closest to the game's own text (the game draws its text from its own files, so it can't be used directly). Consolas and Lucida Console keep every letter the same width, so numbers and timers don't shift as they count. Any other font installed in Windows: `//libra font <its name>`.

## It learns real debuff durations
When a debuff wears off, Libra remembers how long it really lasted: your last 8 times for each spell, and for each spell on each kind of monster, using the middle one. A guessed time stays on screen until the game says it wore off, with a +seconds counter. Stun is learned by cast number on each monster, Sleep and Petrify only when they wear off on their own. `//libra dur <debuff> <seconds>` sets one yourself.

## HP bars over heads (on by default)
Lua can't see the game's camera, so a small helper (`libs/_LibraEyes6.dll`) works out where heads are on screen. It's built on Broguypal's SceneHook (as TargetRing is); the source is in `src/`. It only reads where things are drawn. If it ever gives you trouble, delete it and the rest of Libra keeps working. `libs/_WindowerMemory.dll` reads the camera's distance (from XICamera), so the bars can move above names when you zoom out; if the camera can't be read, that part just turns itself off.

`//libra overhead` turns them off or on again, `//libra overhead setup` lets you drag them into place.

## Commands
Drag any of its bars any time; Ctrl + mouse wheel over one makes it bigger or smaller.

- `//libra` or `//libra setup` - the settings window
- `font <name>` - use any font installed in Windows
- `lock` | `unlock` - the target bar fixed in place
- `windows under | top | hide` - other addons' windows cover it, it covers them, or it hides while you use one
- `theme <name> | next | prev` - 31 colour themes (`//adm theme` switches it with my other addons)
- `panel` - the theme background on / off (off: like FocusTarget)
- `self` | `sub` - your actions bar / the sub target bar on / off
- `overhead` - HP bars over heads on / off; `overhead bars | self | names | fx | selffx | mobs` - each part
- `overhead lift <yalms> | moblift <yalms> | iconheight <pixels> | status`
- `overhead mobheight up | down | <yalms> | reset` - for the monster you're targeting
- `size <0.4-2.5>` | `width <150-900> [target|sub|self]` | `pos <x> <y>` | `reset`
- `hp | action | fighting | debuffs | buffs | mybuffs | timers | mine` - turn each part on / off
- `chunknames` - what took each HP chunk; `abbr <name> = <short>` - your own short names
- `aggro [on|off|up|down|jobs|bg|max <1-15>|check]` - the aggro list
- `jobs [target|overhead|nearby|dynamis|everywhere]` - monsters' jobs, and where
- `dur <debuff name> <seconds>` - set a debuff's duration yourself (0 = forget it)
- `show` | `hide` | `demo` (made-up targets for testing and screenshots) | `anon` (no player names, for videos)
- `sync` - copy this character's setup to your other characters
- `lite [on|off]` - just the bar on this character: no animated effects, moments or bars over heads (handy on alts; kept through `sync`)
- `updates` - look for a new version now; `updates off | on`

A new install starts with the Water theme, a little bigger than normal, with big hit effects, what took each HP chunk and the bars over heads on; change any of it in `//libra setup`. Settings are kept per character in `data/<name>.lua`, and each game window only acts for itself.

## Credits
- Look, claim colours and element icons (`img/elements`) from FocusTarget by Dean James (Xurion of Bismarck)
- The target and aggro ideas, and the Dynamis job list (`mobjobs.lua`), from Bars by Keylesta
- `libs/_LibraEyes6.dll` built on SceneHook / TargetRing by Broguypal (BSD 3-Clause, see `THIRD_PARTY_NOTICES.txt`)
- `libs/_WindowerMemory.dll` from XICamera (Hokuten)
- Corsair roll values from Windower's RollTracker (Thomas Rogers)
- `icon_extractor.lua` by Rubenator
- Effects rendered from FFXI's own effect files; everything else by Draylo
