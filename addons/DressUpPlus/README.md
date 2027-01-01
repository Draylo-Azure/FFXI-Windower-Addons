# DressUpPlus

A Windower 4 addon for Final Fantasy XI. Look like any monster, NPC or gear in the game, and turn your trusts, avatars, other pets, players, NPCs and even the enemy you're fighting into them, too. Only you see it: what you look like is never sent to the server or to other players.

**This is a beta.** There are over 2,000 models in it, and many of them are still being worked on. Some may stand, move or attack a little strangely, and a few may not work yet. If you find one, please say which monster, which job, what looked wrong, and what `//dup check` answers.

## Install

1. Put the `DressUpPlus` folder in `Windower/addons`.
2. If you use DressUp, unload it: `//lua u dressup`. Both change the same thing. (`//dup retire` renames its folder to `DressUpOLD`, so it isn't loaded by mistake. `//dup retire undo`: back.)
3. Type `//lua load dressupplus`. To load it every time, add `lua load dressupplus` to `Windower/scripts/init.txt`.
4. For everything it can do, also get [XIPivot](https://github.com/HealsCodes/XIPivot). Without it all the monsters are there, but not Odin 2 (on foot), the Santa Leafkin, the Christmas Rosulatia, the Christmas Cait Sith and the NPCs that learn to fight: those are models it makes on your PC, and XIPivot is what shows them. Your game folder is never changed.

## Try these

| Type | What happens |
|---|---|
| `//dup` | The window: click a line, type part of a name, and see it before you take it |
| `//dup tonberry` | You're a Tonberry. `//dup random`: anything |
| `//dup odin 2` | Odin on foot, with moves and an entrance made from the game's cutscenes (needs XIPivot) |
| `//dup christmas rosulatia` | Rosulatia with glowing lights, sparkling earrings and a bow. `//dup santa leafkin`: a Leafkin in a Dream Hat, with a candy cane (both need XIPivot) |
| `//dup christmas cait sith` | Cait Sith in a Dream Hat with a swinging tail (needs XIPivot) |
| `//dup play` | The next of your monster's own moves, without a fight. `//dup play attack`: its attacks |
| `//dup <t> alexander` | Whoever you target: a player, trust, pet, NPC or the enemy. `//dup <t> normal`: back |
| `//dup pet bahamut` | Your pets look like Bahamut: he lands from the sky, and Blood Pacts show his moves |
| `//dup trusts random` | Each of your trusts is another monster |
| `//dup all random` | You and your whole party, each another monster |
| `//dup scale 200` | Twice as big. 10 to 1000 percent |
| `//dup set ares` | A whole set of gear. `//dup lock` keeps it, whatever you swap |

`//dup normal` is yourself again, `//dup reset all` everybody. `//dup help` shows every command in the window, ready to click, and [COMMANDS.md](COMMANDS.md) explains them all.

## What it does

- Over 2,000 models by name, any size, with a picture you can turn.
- Monsters fight with their own moves: weapon skills, Blood Pacts, abilities and blue magic show as something that body really does. Damage and skillchains are as always.
- Avatars and other pets arrive and leave in their own way, and go by the monster's name over their head and in the log. GearSwap still sees the real pet.
- NPCs that can't fight can learn it from somebody with the same build (`//dup fight scan`, once; needs XIPivot).
- Gear, race and face for you or anyone else; saved looks, also by job; no blinking when gear changes.
- Other players' weapons without the glow (`//dup glow off`); yours and your own characters' keep it.
- An alarm when an attack knocks your weapon off.
- Every character has its own settings, so several game windows at once are fine.

None of these are needed, but it works with them if you have them: XICamera (the camera follows your size), Libra (names of moves), Anon, JobChangePlus and AddonManager.

## Good to know before you use it

- **It changes the running game's memory.** Windower can't do everything from a script, so small DLLs in `libs` change the size of what's drawn, the name over a pet, and how a monster's body casts and arrives. They change no file of the game, and it's all put back when you unload the addon. The source of DressUpPlus's own is in `src`.
- **Your antivirus may complain about the DLLs.** They're small and not signed, and they read and change another program's memory. You can build DressUpPlus's own yourself with `src/build.sh`.
- **What goes to the server:** nothing about looks. Now and then it asks the server to say again what somebody looks like, the same request the game sends itself. The rest only happens if you ask for it: the party chat alarm when gear is knocked off (off unless you turn it on), getting off a mount, and Wear It For Real, which uses JobChangePlus.
- **The internet:** at most once an hour it reads one text file from this addon's page to tell you about a new version. It never downloads or installs anything. `//dup updates off` turns that off.
- **After a game update** some of it may switch itself off: the DLLs look whether the game's code is still what they know, and leave it alone if not. Looks themselves keep working. Wait for a new version, or say so if there is none.
- **If the game closes** right after a new model, that model is taken off at the next start, so you can always log in.
- **Use it at your own risk.** Third-party tools are against the game's rules.

## Credits and licence

By Draylo, made with AI help (Claude). DressUpPlus is free software under the GNU General Public License, version 3 (see `LICENSE`), and comes with no warranty.

It's a rework of DressUp by Cairthenn (BSD 3-Clause). Monster numbers, moves, gear numbers and many names come from LandSandBoat (GPL-3.0), other names from AltanaView's lists. Item pictures use Rubenator's icon_extractor (BSD 3-Clause). The memory helper `libs/_WindowerMemory.dll` is from XICamera by Hokuten (BSD 3-Clause). Model file layouts were learned from Vanalytics by Soverance Studios (MIT), packet layouts from atom0s' XiPackets, and what is where in memory from Ashita's plugin headers and TargetRing by Broguypal (BSD 3-Clause). The game's sounds are read with FFmpeg's ATRAC3 decoder (LGPL 2.1 or later). Their notices are in `THIRD_PARTY_NOTICES.txt`.

Final Fantasy XI is Square Enix's. This addon isn't made or approved by them. The monsters, their motions and their sounds are read from your own copy of the game.

## Drawn On The Graphics Card

Its window is drawn on the graphics card by Easel, which comes with the addon (`easel.lua` and `libs/v11-easel.dll`). There's nothing to set up, and if it can't start, Windower draws the addon as before.

* `//easel off dressupplus` goes back to Windower's drawing, `//easel on dressupplus` turns it on again.
* If Windows says `v11-easel.dll` is in use when you unzip an update, choose Skip: it's the same file.

Source: the `easel` branch of github.com/Draylo-Azure/FFXI-Windower-Addons. Its hook in the game's frame is from [nui](https://github.com/jintawk/nui) by jintawk (BSD 3-Clause, see `libs/LICENSE_nui.txt`).
