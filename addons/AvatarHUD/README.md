# AvatarHUD

A Summoner window for Windower 4: your avatar, moving, with its HP, TP and blood pact timers, your favorite pacts one click away, and a row of icons to summon one when none is out.

## The window
- **Your avatar, moving:** its own animations from the game's models (standing, fighting, running, every blood pact, the long summoning from the cutscenes). It does what your real avatar does. Click the picture for a still picture instead.
- **Zoom:** scroll over the picture to zoom in on the spot under the mouse, hold the right button and drag to move it. Remembered for each avatar.
- **HP, TP, Rage and Ward timers,** with a red flash when its HP gets low (`//avh warn <0-99>`).
- **Favorite pacts:** a Rage and a Ward for each avatar next to its name (two of each if you like, `//avh layout a|b`). Click to use one, right-click to pick another pact, who it goes on (your target, the battle target, the party member with the lowest HP...) and whether it goes off at once or waits for the timer. Point at one for what it does.
- **Avatar's Favor** button in the corner of the picture: point at it for what it gives at your skill, click to use it. To turn it off, double-click it, then double-click again when it asks "Sure?".
- **Release button** in the upper left corner of the picture: click it, then click again when it asks "Sure?".
- **Apogee:** a button in the lower right corner of the picture. Click to use it; it shows how long until it is ready and glows while it is on.
- **Window layout:** right-click the picture and pick where the avatar sits: left, right, on top (downward) or at the bottom with the buttons on top (upward). Or `//avh window left|right|down|up`.
- **Change avatar:** right-click the picture for a list of everything you can summon. Odin and Alexander (they use your 1HR) and Atomos need two clicks, so you never use one by accident.
- **Looks:** a banner round its name and a glowing frame round the window in its element (fire for Ifrit, ice for Shiva, darkness for Odin...), and a moving background for each avatar and spirit: notes for Siren, embers for Ifrit, snow for Shiva, bubbles for Leviathan, lightning for Ramuh, wind for Garuda, rocks for Titan, sword slashes for Odin, light for Alexander, a void for Atomos, bats for Diabolos, a moon for Fenrir, dice for Cait Sith (the real ones from Level ? Holy) and a ruby for Carbuncle. Each can be turned off.
- **Avatar icons:** every avatar has new icons made from its own 3D model: portraits standing, fighting and casting, and close-ups of the face from up to seven angles, with a crystal in its element behind it (a moon behind Fenrir, full or half, Carbuncle's ruby, a dark portal for Diabolos, Altana's light for Cait Sith, the maw of the Walk of Echoes for Atomos, a geomancer's bell for Siren). Right-click the picture or the row and pick **Choose Icons**, or `//avh icons`, for a window with them all: click one to use it. Under the list, a big copy of the icon in use: drag it to move what's behind the avatar (or the avatar, with the Avatar button), Ctrl + mouse wheel over it to make it bigger or smaller, Reset to put it back. Or click one of 20 ready-made layouts, or drag a layout or a picture into that frame. The game's own icons are there too, as they first were and with the crystal, moon or ruby behind them.
- **DressUpPlus:** if you use it to show your avatar as a monster, the window shows that monster and its name, drawn from the game's files as it moves.

## The row of icons
With no avatar out, a small row of icons takes the window's place: click one to summon it. The last icon is the spirit that gives the most MP for today's day and weather.
- The one you point at lights up and its banner shows above it; the one you click grows over a summoning circle until it's out.
- Right-click an icon for 26 layouts: one, two or three rows, columns, half circles, a circle, a spiral, a heart, squares, a diamond, a pyramid, a wave, a turning summoning circle, two rings, a carousel, and "Part here" to turn the line at any icon.
- **Around another addon:** the icons can stand along the edge of the MiniMap or EquipViewerPlus window and follow it when you move it, or along a frame you draw round anything else.
- Its own size and place, apart from the window.

## With a gearswap
The gear-mode buttons (pet gear, caster/melee, DT, accuracy, weapon lock, 1HR) and the Elemental Siphon button work together with my SMN gearswap, which isn't public yet. Without it they simply don't show, and everything else works.

## Commands
`//avh` followed by:
- `theme <name>|next|prev` · `size <0.5-3>` (or Ctrl + mouse wheel over it) · `always` (stay on screen with no avatar)
- `animated` · `zoom <1-4>|off` · `banner` · `glow` · `back` · `monsters` · `favorites` · `layout a|b` · `window left|right|down|up` · `buttons`
- `row` (show or hide the row) · `row <layout>`, for example `row 2` or `row circle`
- `summon <avatar>` · `release` · `favor` · `rage|rage2|ward|ward2 <pact>|none`
- `icons` (the icon window) · `demo` (made-up numbers, for screenshots) · `reset` · `updates`

Drag it anywhere at any time. Settings are saved per character in `data/`, so several game windows never overwrite each other, and only the window you click acts.

## Install
Download both `AvatarHUD.zip` and `AvatarHUD_part2.zip` and unzip both into `Windower/addons/`: they fill the same AvatarHUD folder (GitHub takes no file over 100 MB). Without part 2, Leviathan, Odin, Ramuh, Shiva, Siren and Titan show a still picture, and it tells you in chat, and the avatar icons are the game's own. Then `//lua load AvatarHUD`.

## Size
About 134 MB, almost all of it the avatars' animations, packed into a few files in `anim/`, and their icons, packed into `icons/a.pack` (unpacked into `icons/a/` as you use them). Frames are unpacked into `frames/` the first time they're needed, which can add up to about 100 MB more over time. You can delete that folder whenever the game is closed.

## Credits and licence
By Draylo. The pet packet handling and the avatar pictures in `images/` come from SMN-HUD by Nalfey (BSD 3-Clause). The model reader in `libs/_AvatarLook4.dll` (source in `src/`) uses what was learned from Vanalytics by Soverance Studios (MIT); it only reads the game's files and never touches the running game. Blood pact icons are the game's own. See `LICENSE.txt`.

## Drawn On The Graphics Card

Its window is drawn on the graphics card by Easel, which comes with the addon (`easel.lua` and `libs/v11-easel.dll`). There's nothing to set up, and if it can't start, Windower draws the addon as before.

* `//easel off avatarhud` goes back to Windower's drawing, `//easel on avatarhud` turns it on again.
* If Windows says `v11-easel.dll` is in use when you unzip an update, choose Skip: it's the same file.

Source: the `easel` branch of github.com/Draylo-Azure/FFXI-Windower-Addons. Its hook in the game's frame is from [nui](https://github.com/jintawk/nui) by jintawk (BSD 3-Clause, see `libs/LICENSE_nui.txt`).
