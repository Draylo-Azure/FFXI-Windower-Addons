# Libra (//libra)

By Draylo. Your target, big and clear, and since 2.0 a lot of it drawn right in the game's world: names, HP bars, rings, shields, holograms and how
monsters die. **It's a work in progress:** some monsters' names or shields may sit too high or too low, and a game update can switch parts of it off
until Libra is updated. Tell me on Discord (**@Draylo**) which monster it was and I'll fix it.

Type `//libra` for the settings. **Basics**, the first page, has the eight things most people change, and a few whole looks to try.

## Drawn In The World

- **Names and HP bars** over your target, players, NPCs and monsters, in place of the game's own: behind walls and menus as the game's would be.
  With its debuffs, level and job, a living background (about 60) and a target arrow (28, from the game's own models). `//libra name` turns them off
- **Rings** under your target, you, your party, doors and things: over 400, from the game's own spell effects. By job, one for each monster, for mages,
  fighters, notorious monsters, or this area. They react to casts, skillchains and hits
- **Shields** round you, your party and monsters for buffs, ailments, abilities, two-hours, any spell and hits taken. Over 100 have a look of their own,
  and each can be changed: shape, surface, color, model, size, avatar, countdown, sound
- **Kills and the fallen:** over 50 ways for a monster to go (Boss Fade, Pyreflies, Zantetsuken, Diamond Dust, Mog Bomb ...), with sounds, and something to
  watch over whoever is down
- **Holograms:** where a monster's move will land and whether you're safe, a dome when a magic burst is open, your TP filling up, low HP, level up
- **Quest marks** over NPCs, with a card about the quest when you point at one

Everyone sees only their own: nothing of it is sent to the server.

## Sets

Whole looks in one click: `//libra set final fantasy vii`, `zantetsuken`, `moogle party`, `fight helper` ... `//libra set list` names them.

- `//libra set back`: what you had before you tried one. It's kept, after a reload too
- `//libra set normal` (or `off`): how Libra starts. `//libra set names and bars only`: no effects at all
- `//libra set save <name>`: keep your own, all of Libra or only parts of it. Sets can change by themselves in big fights, in town or by job (Sets, By Itself)

## Too Much, Or Too Slow?

- `//libra set names and bars only`, or Basics
- `//libra lite`: no animations on this character. Good for the others when you play several
- `//libra ring window focus`: effects only in the game window you're in (that's how it starts)
- `//libra shield off`, `//libra sound off`, `//libra ring off`, `//libra name`: each part by itself

## The Rest

- Target bar, sub target, focus target (`//libra focus`), your own actions, an aggro list, damage effects matched to the attack, debuffs with the time left
- Learns real debuff durations when they wear off; `//libra dur <name> <seconds>` sets one yourself
- Drag anything, any time. Ctrl + mouse wheel over it: bigger or smaller. 31 themes. Settings per character in `data/<name>.lua`, `//libra sync` copies them
- Works with the XIris renderer (2.0.11): effects on the body itself (stone, ice, melting away, dozing off) show there too, by letting the game draw
  whoever has one while it lasts (`libs/_LibraBody1.dll`, source in `src/`). Without XIris it does nothing. `//libra xiris off` turns it off
- `//libra help` lists every command

Your own sounds go in `sounds/mine` (.wav or .mp3), your own arrows in `arrows` (.png).

## If Something Goes Wrong

Each part has a helper in `libs`. If the game ever crashes with Libra, delete `_LibraShade56b.dll` (rings, shields, kills, holograms) or `_LibraPlate14.dll`
(names); the rest goes on without it. Every helper looks before it reads: if the game isn't as it expects, it stops by itself and says so. Their source is in `src`.

If Windows says a file in `libs` is in use when you unzip an update, unload Libra on every character (`//send @all lua u libra`), or choose Skip for `v11-easel.dll`:
it's the same file.

## Drawn On The Graphics Card

Its window is drawn on the graphics card by Easel, which comes with the addon (`easel.lua` and `libs/v11-easel.dll`). If it can't start, Windower draws the addon as before.
`//easel off libra` goes back to Windower's drawing, `//easel on libra` turns it on again. Source: the `easel` branch of github.com/Draylo-Azure/FFXI-Windower-Addons.
Its hook in the game's frame is from [nui](https://github.com/jintawk/nui) by jintawk (BSD 3-Clause, see `libs/LICENSE_nui.txt`).

## Credits

FocusTarget by Xurion (the look, element icons), Bars by Keylesta (target and aggro ideas, the Dynamis job list), TargetRing and SceneHook by Broguypal (drawing in the
game's world), ffxi_world_draw by Genoxd (the camera), icon_extractor by Rubenator, InfoBar by Kenshi, BG Wiki and FFXIclopedia (levels and jobs), RollTracker by Thomas
Rogers, LandSandBoat (notorious monsters, doors), ximeshes by InoUno, FFmpeg and PPSSPP (the game's sound format), dr_mp3 by David Reid, atom0s. Licenses: THIRD_PARTY_NOTICES.txt.
