# AutoTargetPlus

Quick, sensible auto-targeting for Windower 4. When your target dies, it moves you to the next monster that is already fighting your party, at once and only once. It never pulls anything new and never leaves a fight halfway. It works everywhere, not only in Limbus.

It started out as LimbusTarget, so `//lt` still works, and it offers to retire the old LimbusTarget folder (see below). The fast switching is based on Toast's ATA addon.

Built for multiboxing: settings are saved per character. Load it on the character the others follow (or on each character that uses auto-target by itself).

## The three ways it works

It picks one way by itself, from the game's auto-target setting and your choices, and never mixes them.

- **Fast** (`//atp fast on`, and the game's auto-target off: `/autotarget off`). The moment your target dies it switches you to the next monster. Nothing else is choosing, so your target moves once. The game drops you out of the fight after a kill when its auto-target is off, so AutoTargetPlus puts you straight back in.
- **Smooth** (`//atp fast on`, the game's auto-target on, and `//atp smooth`; **off by default**). The game keeps you fighting after a kill, because its auto-target is on. AutoTargetPlus picks the next monster as Fast does, and if the game picked a different one, your screen shows AutoTargetPlus's pick instead and the server is told the same. No drop-out, and your target moves once.
  - **Outside programs can get in its way.** A multibox tool that makes your other characters assist your main may send them to the game's own pick instead of yours, because it reads the game's auto-target message before any addon can change it. If your other characters wander off to a different monster, leave Smooth off and use Fast.
- **Fix** (any other time). The game's auto-target chooses. If it picked a pet, or something far away while a closer monster is fighting you, that one pick is corrected.

## What it picks

- Only monsters already fighting your party (claimed by you, or hitting or being hit by one of you), within `Furthest Away` (20 yalms by default). Never pets.
- **Zone rules:** kinds of monster picked first in a zone. Odyssey (Sheol) comes with **Agon first**. Add your own on the Zone Rules page of the window, or with `//atp first <names>` in that zone.
- After that, by **Nearest**, **Lowest HP**, **Highest HP** or **Same Kind** (`//atp prefer ...`).
- A monster you switch away from yourself is left alone for a minute, and one that uses Invincible or Perfect Dodge for 30 seconds. They're only picked if nothing else is fighting you.
- **Lock back on:** if a weapon swap or blink drops your lock-on, it locks back on to the same monster (monsters only).
- **Find a target:** engaged with nothing targeted, it picks the next monster fighting your party.

## The window

Type `//atp` to open it. Drag it anywhere, **Ctrl + mouse wheel** sizes it, **Esc** closes it. It has three pages:

- **Targeting:** the on/off switches, how it picks, the distances, and buttons for the game's auto-target.
- **Zone Rules:** this zone's rule, with Add A Kind (a list of the monsters around you) and a list of every zone with a rule.
- **Spread + Look:** Spread (each character takes a different monster), the theme, size and click sounds.

**Copy To My Other Characters** copies how it picks, the zone rules, messages and look.

## Commands

- `//atp` the window · `//atp status` the settings in chat
- `//atp on | off` · `//atp fast on | off` · `//atp smooth`
- `//atp at on | off` the game's auto-target here · `//atp at all on | off` · `//atp at mules on | off` (everyone but this character)
- `//atp first <names>` · `//atp first clear` · `//atp prefer near | lowhp | highhp | same`
- `//atp maxdist <n>` · `//atp range <n>` · `//atp anywhere` · `//atp quiet` · `//atp relock` · `//atp find`
- `//atp spread on | off` · `//atp spreaddist <n>` · `//atp helper on | off`
- `//atp log` writes one line per switch to `data/switches_<name>.log` (off by default)
- `//atp theme <name> | next | prev` · `//atp sync` · `//atp updates` · `//atp retire`

## Replacing LimbusTarget

If the old LimbusTarget is still in your addons folder, AutoTargetPlus says so once in chat and asks. `//atp retire` unloads LimbusTarget and renames its folder to `LimbusTargetOLD`, so the two can't run at once. `//atp retire undo` puts it back, `//atp retire no` stops the question. Your LimbusTarget settings aren't carried over, so set range and the rest again if you changed them.

## How it changes your target

It sends the same switch-target and engage requests the game sends when you do them by hand, and moves the target arrow on your screen without waiting for the server's reply. In Smooth mode it also replaces the game's auto-target pick on your screen with its own. Like any Windower addon this is against Square Enix's terms of service in principle; use it at your own risk.

## Credits

Fast switching based on ATA by Toast (BSD 3-Clause, https://github.com/toast-ffxi/FFXIAddons). Window and drawing from Draylo's other addons.

## Drawn On The Graphics Card

Its window is drawn on the graphics card by Easel, which comes with the addon (`easel.lua` and `libs/v11-easel.dll`). There's nothing to set up, and if it can't start, Windower draws the addon as before.

* `//easel off autotargetplus` goes back to Windower's drawing, `//easel on autotargetplus` turns it on again.
* If Windows says `v11-easel.dll` is in use when you unzip an update, choose Skip: it's the same file.

Source: the `easel` branch of github.com/Draylo-Azure/FFXI-Windower-Addons. Its hook in the game's frame is from [nui](https://github.com/jintawk/nui) by jintawk (BSD 3-Clause, see `libs/LICENSE_nui.txt`).
