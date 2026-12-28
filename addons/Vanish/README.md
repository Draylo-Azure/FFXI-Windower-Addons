# Vanish

Hides players, NPCs, trusts, pets and monsters on your own screen. `//van` opens the window; `//van help` lists every command.

**Install:** unzip `Vanish.zip` into `Windower/addons/`, then `//lua load vanish`. It tells you in chat when a newer version is out (`//van updates off` turns that off).

**What it sends to the server:** hiding happens on your screen only. To show someone again, Vanish asks the game server for that character's details, using the same request the game itself sends when it needs them (at most five a second). Nothing else is sent.

| Switch | Hides |
|---|---|
| players | everyone outside your party and alliance |
| npcs | town NPCs (Home Points, Moogles, ??? and similar stay) |
| trusts / pets | other people's |
| dead | monsters, the moment they die |
| claimed | monsters claimed outside your alliance |
| mobs | idle monsters that aren't yours and aren't fighting (they still aggro) |
| auras | Geomancer circles around everyone but you |
| effects | other people's spells and attacks that don't involve you |

Each switch is `show`, `hide`, `fight` (hidden only while you're fighting) or `near` (only while you're close to an entrance, exit, conflux or warp): `//van hide players`, `//van hide players fight`, `//van hide players near`, `//van show players`.

- `//van entry` - players, trusts and pets near entrances (again to undo)
- `//van entry range 20` - how close counts, in yalms (15)
- `//van entry add` / `//van entry remove` - your target (or a name) counts as an entrance

- `//van focus` - in fights, only your alliance, its monsters and anything already attacking
- `//van check` - what it sees right now, if someone isn't hiding
- `//van peek` - everyone back for 10 seconds
- `//van <name>` - hide someone near you, e.g. one spamming spells next to you; again to bring them back. The first few letters are enough (`//van spam` for Spammerguy) if nobody else's name starts the same. Their spell and attack effects go too
- `//van <t>` - hide your target. Players are hidden by name. A monster (or an NPC that shares its name with others nearby) is hidden alone, by its ID, until you leave the zone. They vanish as soon as you target something else (a hidden one can't be targeted, so use `//van <name>`, `//van forget <name>` or the x in the window's Names tab to bring them back)
- `//van only <t>` / `//van only <ID>` / `//van only <name>` - hide every monster except these, until you leave the zone. Made for lottery NMs: target the placeholder (or give its ID), then add the NM's name, so it shows the moment it pops. Each one adds to the list. `//van only list` shows it, `//van only off` brings every monster back. Monsters your alliance claimed, your target, and unclaimed ones fighting someone (maybe you) still show
- `//van name <name>` / `//van keep <name>` / `//van forget <name>` - by name, `*` = anything, no name = your target
- `//van everyone <command>` - on all your characters

- `//van party|mine|useful show|hide` - whether your party, your other characters and useful NPCs always stay (also in the window's Options tab)

Never hidden, unless you change that in Options: your party and alliance, your other characters, useful NPCs. Never hidden at all: you, your party's pets and trusts, your target, monsters your alliance claimed, doors, lifts and ships.

Hidden characters can't be targeted. NPCs come back by themselves during cutscenes. Settings are kept per character in `data/`.

Entrance positions in `entries.lua` are from the LandSandBoat project (github.com/LandSandBoat/server).

`//van sync` copies this window's setup to your other characters. In the window, right-click Options > Copy to my other characters to choose who is left out; that choice is remembered for every sync from this character. `//van sync except <names>` leaves out more, `//van sync all` leaves out nobody.

Esc closes the window if it's the last thing you opened or clicked.

## Drawn On The Graphics Card

Its window is drawn on the graphics card by Easel, which comes with the addon (`easel.lua` and `libs/v11-easel.dll`). There's nothing to set up, and if it can't start, Windower draws the addon as before.

* `//easel off vanish` goes back to Windower's drawing, `//easel on vanish` turns it on again.
* If Windows says `v11-easel.dll` is in use when you unzip an update, choose Skip: it's the same file.

Source: the `easel` branch of github.com/Draylo-Azure/FFXI-Windower-Addons. Its hook in the game's frame is from [nui](https://github.com/jintawk/nui) by jintawk (BSD 3-Clause, see `libs/LICENSE_nui.txt`).
