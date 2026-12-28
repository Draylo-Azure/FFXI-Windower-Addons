# Libra (//libra)

Your target, big and clear. Private addon by Draylo, v1.0.0.

- Target name, big, in its claim colour (FocusTarget's colours), with HP % and a thin HP bar
- Under it: what it is doing (casting, readying a TP move, using an item) and on whom, in the
  element's colour with its icon; or who it is fighting while idle
- Debuffs on it (yours first, then your party's; other players' are faded) with icons and time left
- Learns real debuff durations when they wear off; `//libra dur <name> <seconds>` sets one yourself
- Drag it any time; Ctrl + mouse wheel over it: bigger / smaller
- 31 themes: `//libra theme <name> | next | prev` (`//adm theme` switches it with the other addons);
  `//libra panel` puts the theme background behind it (off by default, like FocusTarget)
- Settings per character in `data/<name>.lua`; each game window only works for itself
- `//libra demo` shows a made-up target for testing and screenshots
- Level and ID (off to start): `//libra level`, `//libra id`, or Target in the settings. A small line above the target's name: Lv 78-80 EP, its job, (1A3).
  `//libra beside` puts them level with the name instead: level on its left, job and ID on its right (`//libra above` goes back)
- The same right on the monster (off to start): `//libra overhead target`, or Target in the settings. Just under its HP bar: Lv 78-80  WAR  (1A3).
  Its HP bar stays up with it (`//libra overhead target bar` turns that off). Drag the words with the mouse, any time (also while Libra is
  locked), to put them anywhere: under or beside the bar, above the name, or on the body. They keep that spot on every target as the camera
  zooms and turns. `//libra overhead target under | name | body | reset` puts them in one of those places
- Monsters' HP bars sit just under their names at any zoom: the name's real height is read from the game's own model files.
  Drag the one on your target, any time, to move them all, or `//libra overhead mobbar under | over | reset`
- Every monster's job (off to start): `//libra jobs everywhere`. About 5,000 monsters, from BG Wiki, FFXIclopedia and the InfoBar addon's list; `//libra jobs dynamis` goes back

Commands: theme, panel, size, width, pos, reset, hp, action, fighting, debuffs, timers, mine,
dur, lock, show, hide, demo, help.

Credits: look and element icons (img/elements) from FocusTarget by Dean James (Xurion of Bismarck);
icon_extractor.lua by Rubenator; debuff tracking from Draylo's TimersPlus.

## 1.93.0 - More on monsters' bars
- `//libra setup` > Over Heads > Monsters: HP Bars can now be over Every One Close By, before you pull (the nearest 12)
- Level And Difficulty: how it checks and its level, on the left of its bar (EP 43). A range (EP 41-43) until you `/check`
  it or Widescan shows it. HP % Inside The Bar: the number in the bar itself
- Point at a line there to see it on a made-up monster. Also `//libra overhead moball | level | percent`
- New bar style: Gold Divider (rounded, with a thin gold rim, under a gold line with a gem)

## 1.1.0
- Name, what it's doing and the debuffs are centred, growing outwards from the middle
- Your actions bar (`//libra self`): what you're casting, with the cast time filling the bar, your weapon
  skills, abilities and ranged attacks, and what they did (damage, healing, miss, resist)
- Sub target bar (`//libra sub`): a smaller bar for <st> while you're picking a target
- `//libra setup`: settings window (click a line to change it, drag its title, Ctrl + wheel to resize, Esc closes)
- Each bar is dragged and resized on its own; `size` / `width` take `target`, `sub` or `self`

## 1.7.0
- "readies / casting / using . . ." under the action's name, with animated dots
- Targeting yourself, a party member or a trust: their buffs, in the same row as a mob's debuffs
  (debuffs on them first, on a red square); timers for your own buffs and for spells seen landing on them
  (`//libra buffs` or the settings window turns it off)
- Your actions bar: fills from the middle outwards (spell colour while casting), then silver until you
  can act again, then empty

## 1.54.0 - new settings window, and surer aggro
- `//libra setup` is a proper window now: four tabs (Target, Bars and look, Over heads, Aggro and jobs), switches and dropdowns
- Aggro list: each time a monster hits someone, Libra checks whether the game had already said who it was facing. Once that
  has proven right it's used instead of guessing. `//libra aggro check` says how it's doing

## 1.54.0 - new settings window, and surer aggro
- `//libra setup` is a proper window now: four tabs (Target, Bars and look, Over heads, Aggro and jobs), switches and dropdowns
- Aggro list: each time a monster hits someone, Libra checks whether the game had already said who it was facing. Once that
  has proven right it's used instead of guessing. `//libra aggro check` says how it's doing

## 1.53.0 - aggro list and monsters' jobs
- Aggro list: every monster on you, your party or your alliance, with its HP, who it's on in brackets and its
  sleep timer. A ? means it hasn't acted on anyone yet, or not for a while. Its own box: drag it, Ctrl + wheel to resize.
  `//libra aggro [on|off|up|down|jobs|bg|max <1-15>]`
- Monsters' jobs in Dynamis - Divergence (and some orb battlefields and Master Trials): after the target's name, in the
  aggro list, and next to the HP bars over their heads. Gold: a notorious monster.
  `//libra jobs [target|overhead|nearby|dynamis|listed|everywhere]`
- The job list (mobjobs.lua) and the idea of the aggro list are from Bars by Key

## 1.39.0 - + when it lands, - when it wears
- The sign says what happened, the colour says what kind: + when an effect lands, - when it wears off;
  green for a buff, red for a debuff (in the result line and over heads and monsters)
- Things wearing off now show too: a - with the icon over whoever lost it

## 1.35.0 - what took each HP chunk (optional)
- //libra chunknames (or the settings window): the number over each chunk also says what took it,
  shortened: -12,345 (SB), -9,876 (Expa), -3,210 (SC). When several things hit at once, the biggest one
- //libra abbr <weapon skill or spell> = <short>  sets your own short name

## 1.34.0 - Corsair rolls
- A roll shows + and its icon over everyone it lands on, and in the result line; a Bust shows - and the Bust icon

## 1.33.0 - monster + / - placement
- Low, long monsters (scorpions, crabs, beetles, crawlers...) get their own heights instead of the size guess
- //libra overhead mobheight up | down | <yalms> | reset sets the height for the monster you're targeting
  (every monster of that name gets it; a preview - pops over it each time)

## 1.32.0 - debuffs from damage spells show as -
- Blue magic and other damage that also debuffs (Tenebral Crush's Defense Down, Sweeping Gouge, Tourbillion...)
  now shows "1,234  - [icon]" in the result line and a - over the monster's name, same as a debuff spell
- Debuffs on their own now show "- [icon]" in red instead of "+ [icon]"

## 1.22.0 - HP bars over party members' heads (optional, off by default)
- `//libra overhead` (or the settings window) turns them on; `overhead self` adds one over your own head,
  `overhead names` shows names, `overhead lift <yalms>` moves them up or down, `overhead status` says if the helper runs
- Ctrl + mouse wheel over one makes all of them bigger or smaller; they shrink a little with distance
- A big hit makes the bar pop, and the lost HP drains away like on the target bar
- Needs `libs/_LibraEyes.dll`: Lua can't see the game's camera, so this small helper works out where heads
  are on screen. It's built on Broguypal's SceneHook (as TargetRing is) and shares the game's 3D hook with it.
  Source in `src/`, built with: `i686-w64-mingw32-g++ -std=c++17 -O2 -shared -static -ISceneHook -o _LibraEyes.dll LibraEyes.cpp -Wl,--kill-at`

## Drawn On The Graphics Card

Its window is drawn on the graphics card by Easel, which comes with the addon (`easel.lua` and `libs/v11-easel.dll`). There's nothing to set up, and if it can't start, Windower draws the addon as before.

* `//easel off libra` goes back to Windower's drawing, `//easel on libra` turns it on again.
* If Windows says `v11-easel.dll` is in use when you unzip an update, choose Skip: it's the same file.

Source: the `easel` branch of github.com/Draylo-Azure/FFXI-Windower-Addons. Its hook in the game's frame is from [nui](https://github.com/jintawk/nui) by jintawk (BSD 3-Clause, see `libs/LICENSE_nui.txt`).
