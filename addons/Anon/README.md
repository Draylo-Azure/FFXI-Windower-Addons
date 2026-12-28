# Anon

Gives everyone another name on your own screen, for streams, videos and screenshots. `//anon` turns it on and off in all your game windows.

## Install

1. Unzip into `Windower/addons/`: that puts the `Anon` folder there and `anon_names.lua` in `Windower/addons/libs/`.
2. In game: `//lua l anon`, then `//anon fix` once. It adds one line to `addons/libs/texts.lua` and `functions.lua` (copies of the old ones are kept next to them as `_before_anon.lua.txt`), so other addons show the names too.
3. Restart your game windows.

After a Windower update puts those two files back, `//anon fix` again. To undo it, put the `_before_anon` copies back.

| Command | |
|---|---|
| `//anon` | on or off everywhere (`//anon on here` / `off here`: only this window) |
| `//anon Corwin` | be called Corwin yourself |
| `//anon <real name> <new name>` | choose for someone else, such as one of your characters |
| `//anon <real name> random` | back to a random name (`me` = yourself) |
| `//anon <t> <name>` | whoever you're targeting gets that name (`<t> random` gives a random one back; `<st>` works too). |
| `//anon new` / `new <real name>` | other random names, for everyone or for one |
| `//anon menu` | the window; a real name only shows while the mouse is on it |
| `//anon list` | who is called what |
| `//anon others on/off` | people outside your party too, or only your party |
| `//anon game normal/light/off` | the names the game draws itself |
| `//anon look` | the look window: click a line, type part of a name, pick from the list. The picture on the right shows the piece you point at before you put it on; drag it to turn around. `Empty helm` shows helmets with nobody in them |
| `//anon look random` / `real` | seem to wear a random matching set, or what you really wear |
| `//anon look save <name>` | keep what you wear right now as a look; `//anon look <name>` shows it |
| `//anon look help` | sets by name, single pieces, weapons, other characters |
| `//anon clear` | wipe both chat logs (`clear all`: in all your game windows) |
| `//anon check` | what works right now |
| `//anon fix` | after a Windower update replaced files in `addons/libs` |
| `//anon members all \| mine \| off` | names in the linkshell members list: everyone, only your characters, or real |
| `//anon updates` | look for a newer version now (`updates off` / `on`: whether it tells you when you log in) |
| `//anon theme, size, center, sync, demo, help` | |

Random names stay the same until `//anon new`, and are the same in all your windows.

## How it works

Only what is drawn changes. Nothing is sent to the server, and the game, `//send`, settings files and other addons keep the real names.

- **Chat log:** each line is changed as it is printed.
- **Other addons:** `libs/texts.lua` and `libs/functions.lua` load `libs/anon_names.lua`, which changes names as an addon draws them. Addons that were loaded before Anon was installed need a reload.
- **Names the game draws:** `libs/_AnonNames8.dll` keeps the names in the game's memory changed, and addons that ask for a name are still given the real one. The game also copies names around by itself; turning Anon off (or loading it while off) finds those copies and puts the real names back. Only in the first 3 seconds after Anon is loaded can a real name flash: the other addons have to read its list first. "Light" only changes them while the game draws, and real names can flash. If the game crashes with it, delete the DLL; the rest still works.
- **Typing names:** both the real name and the one you see work in commands, also from an alias or another addon (auto-invites). /tell, /invite and /pcmd add get the real name. For an invite, that one name is left alone in the game's memory until the invite has gone (about a second), because the game looks people in other zones up by it; over heads and in the members list it stays changed. While Anon is off, a name you chose still works in /tell, /invite and /pcmd.
- **Your other game windows:** the names are shared between them. A window that starts later, or comes back after a crash, gets the newest names from the others instead of the old ones in its own settings file.
- **Your gear:** what the server says you wear is changed on the way in, as DressUp does, so only you see it. Any weapon can be shown, whatever you really hold; your swings and weapon skills still follow the real one, so they can look odd.

- **The picture in the look window:** `libs/_AnonLook3.dll` draws your race, face and gear from the game's own model files. It only reads those files, never the running game. Without the DLL the rest of the window still works. Item pictures are made from the game's files too, and kept in `icons/`.
- **The game window's title and taskbar name:** `libs/_AnonTitle2.dll` puts the shown name in place of yours, only in this game's own windows, and puts the old title back when Anon is turned off or unloaded.
- **Linkshells:** while it's on, each linkshell gets a made-up name ("AzureTigers") in your bags, in /check and in linkshell messages, and its message of the day is hidden. The same linkshell always gets the same name. The idea and the colour and animal words are from Lili's WitnessProtection.
- **The linkshell members list:** it comes from the game's search server, which addons never see, so `libs/_AnonList6.dll` finds the open list in the game's memory and writes the shown names over the real ones (real ones back when Anon is off). `//anon members all | mine | off`: everyone, only you and your own characters, or real names. It looks for a list just before each frame is drawn, where lists turned up before, so once it has seen the list it changes the names before they're drawn. The very first time you open one after loading, it can take a few seconds: before streaming, open the members list once.
- **Programs outside Windower** that read the game's memory themselves (Tako, EasyFarm, Scripted...) see the shown names, and can take you for a different character. Close them while Anon is on, or use `//anon game light` (names can flash) or `off`.

## What it doesn't change

Lines already in the chat log (`//anon clear`), pictures, Windower plugins, linkshell colours and /search results (the game doesn't keep those names as text). Someone whose name is also a game word (Haste, Light) is only changed at the start of a chat line, in brackets, or standing alone.

## Credits

By Draylo. The idea, which messages carry names, and the linkshell names from Lili's WitnessProtection. The draw hook is Broguypal's SceneHook, and finding the character list is from TargetRing (both Copyright (c) 2026, Broguypal, BSD 3-Clause, see THIRD_PARTY_NOTICES.txt). The gear list is from LandSandBoat's item tables (GPL-3.0), DressUp by Cairthenn (Copyright (c) 2013, BSD 3-Clause) and Windower's item list. Item pictures use Rubenator's icon_extractor (Copyright (c) 2021, BSD 3-Clause, notice in the file). The model file layouts are from the Vanalytics project (Copyright (c) 2026 Soverance Studios, MIT). Source and build lines are in `src/`.

## Drawn On The Graphics Card

Its window is drawn on the graphics card by Easel, which comes with the addon (`easel.lua` and `libs/v11-easel.dll`). There's nothing to set up, and if it can't start, Windower draws the addon as before.

* `//easel off anon` goes back to Windower's drawing, `//easel on anon` turns it on again.
* If Windows says `v11-easel.dll` is in use when you unzip an update, choose Skip: it's the same file.

Source: the `easel` branch of github.com/Draylo-Azure/FFXI-Windower-Addons. Its hook in the game's frame is from [nui](https://github.com/jintawk/nui) by jintawk (BSD 3-Clause, see `libs/LICENSE_nui.txt`).
