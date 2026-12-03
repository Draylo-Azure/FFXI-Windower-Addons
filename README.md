# Draylo's FFXI Windower Addons

Windower 4 addons for Final Fantasy XI, built for **multiboxing**. Each one works with several game windows open at once: settings are saved per character, and the windows don't clash with each other.

## Install

1. Download the zip from [`downloads/`](downloads).
2. Unzip it into `Windower/addons/`, so you end up with `Windower/addons/<AddonName>/<addonname>.lua`.
3. In game, type `//lua load <addonname>`, or add `lua load <addonname>` to `Windower/scripts/init.txt` to load it every time.

---

## WyvHUD — Dragoon wyvern HUD
| Normal | With TP bar | Low HP |
|---|---|---|
| ![WyvHUD](previews/wyvhud.png) | ![WyvHUD with TP bar](previews/wyvhud_tp.png) | ![WyvHUD low HP](previews/wyvhud_low.png) |

A big picture of your wyvern with its HP bar (plus an optional TP bar). When HP runs low, the panel turns red, shows "LOW HP!" and switches to a resting pose. It only shows while you're DRG with a wyvern out.

The wyvern pictures are included and work straight away. To use your own, replace `images/wyvern.png` and `images/wyvern_low.png` (the resting pose).

- `//wyv test` show it with sample values so you can drag it into place
- `//wyv tp` show or hide the TP bar
- `//wyv size <n>` scale it (1 = default, 1.5 = 50% bigger)
- `//wyv warn <n>` LOW HP warning at or below n% (default 25, 0 = off)
- `//wyv color r g b` · `//wyv reset`

*Based on SMN-HUD by Nalfey (BSD 3-Clause).* [Download](downloads/WyvHUD.zip)

## LimbusTarget — better auto-target in Limbus

In Temenos and Apollyon, when your target dies and the game's auto-target picks a **pet** or a monster **4+ yalms away**, it switches you to the nearest monster that's already fighting your party instead (including slept or unclaimed ones that have aggroed). It never pulls idle monsters, never stays on a pet, and disengages if only pets are left. A manual `/assist` or target change is never touched.

- `//lt on|off` · `//lt range <n>` (what counts as far, default 4) · `//lt quiet` · `//lt status`

Run it on whichever characters use auto-target; each one decides for itself. [Download](downloads/LimbusTarget.zip)


## Reraise — icon display
![Reraise](previews/reraise.png)

Replaces the constant red text with the Reraise status icon:
- **Have it:** the icon glows and shows where the Reraise came from and the time left, e.g. "RR IV - 42m".
- **Missing it:** the icon is greyed out with a red X.
- **Wears off:** one chat line, a pulse and a chime.
- **Dangerous zones:** a big warning when you enter Sortie, Odyssey, Omen or Dynamis [D] without Reraise.
- **All your characters:** an optional row shows every character's Reraise status in one window.

Commands: `//rr row` · `icon` · `sound` · `warn` · `size <n>` · `lock` · `testwarn` · `text`

*By DTR (BSD 3-Clause); icon display by Draylo.* [Download](downloads/Reraise.zip)

## TreasurePool — modern treasure pool
![TreasurePool](previews/treasurepool.png)

A draggable treasure pool with item icons, a timer bar for each item, and the current highest lot. `//tpool test` shows sample items.

*By Kenshi (BSD 3-Clause); 3.0+ UI rework by Draylo.* [Download](downloads/TreasurePool.zip)

## Hoxne — Hoxne Ampulla helper with gil counter
![Hoxne](previews/hoxne.png)

For the Hoxne Ampulla ("Double Attack"+100%, 1,000 gil per Double Attack proc). Type `//hoxne` and it equips the Ampulla, waits until it's usable, and uses it. While the effect is up it keeps range/ammo locked so GearSwap doesn't swap it off. When the effect wears off it re-uses it once you're idle, with a countdown ("using in 12s") so you can fit a weapon skill or ability in first.

**Gil counter (optional):** `//hoxne gil` shows how much gil the Ampulla has cost you, e.g. `Gil spent: 145,000 (145 procs)` with `Since: (Dec 03 02:10)` below it. It counts the 1,000-gil charges taken while the effect is on and you're fighting, and keeps the total through reloads and logouts until `//hoxne gil reset`.

- `//hoxne` use it · `//hoxne release` unlock and stop · `//hoxne auto on|off` auto re-use
- `//hoxne gil [on|off]` · `//hoxne gil reset` · `//hoxne test` drag the indicator into place · `//hoxne help`

The Ampulla icon (`hoxne.png`) and the gil icon are included. Settings and the gil total are per character. [Download](downloads/Hoxne.zip)

## Segments — MOG SEGMENTS counter for Odyssey
![Segments](previews/segments.gif)

Counts your Moogle Segments in Odyssey (Sheol A, B and C). It stays hidden everywhere else and appears by itself when you zone into Sheol. The camera moogle projects this run's haul as a hologram, and every time you gain segments he turns round to film it while the number counts up. The panel shows your total, your total on entry, and your last and best runs. When you leave it prints the run's result, worked out from your segment total before and after, so the vortex bonus at the end is included.

- `//seg` show the numbers in chat · `//seg reset` restart this run's count
- `//seg show` / `//seg hide` show it outside Sheol so you can drag it into place (drag the title)
- `//seg test` play a pretend gain to see the animation · `//seg size <n>` scale the panel
- `//seg mog off` plain panel without the moogles (it then shows a moogle item icon read from your game files)

Moogle renders by Draylo. Item icons are read by icon_extractor (Rubenator, BSD). Each character keeps its own file. [Download](downloads/Segments.zip)

---

## Notes

- **Terms of service:** like all Windower addons, these are against Square Enix's terms of service in principle. LimbusTarget changes your target and can disengage on its own, and Hoxne equips and uses the Ampulla on its own. Use them at your own risk.
- **Built with AI help:** written with Claude and tested on my own six-character setup. Bug reports are welcome in the Issues tab.
- **Licence:** LimbusTarget and Draylo's additions are BSD 3-Clause (see [`LICENSE`](LICENSE)). WyvHUD (Nalfey), Reraise (DTR) and TreasurePool (Kenshi) keep their original authors' licences, which are in their files.
- **Credits:** thanks to Nalfey, DTR, Kenshi, Rubenator (icon_extractor) and the Windower team.
- **Item icons:** Reraise and TreasurePool pull icons from your own game files the first time they're needed. No game icons are included.
