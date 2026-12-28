# PhantomGemPlus (//pg)

Buys phantom gems, the key items for the high-tier mission battlefields, with merit points: for one character or for all of yours at the same time. All 27 of them, up to Ode of Life Bestowing. By Draylo, rewritten from PhantomGem by Wiener and DTR.

Stand by Trisvain (Northern San d'Oria, J-7), Raving Opossum (Port Bastok, J-11) or Mimble-Pimble (Port Windurst, L-5).

## Just text, no window

Everything works by typing, and the window never has to open (`//pg auto off` stops it opening at the NPC).

- `//pg shadow lord` this character
- `//pg all shadow lord dawn odin` everyone, several gems in one go
- `//pg others <gem>`, `//pg <character> <gem>`, `//pg <character> <character> <gem>`
- `//pg monthly` this month's Records of Eminence battlefield and its gem; `//pg me monthly`, `//pg all monthly` buy it; `//pg monthly set`, `//pg all monthly set` put the objective on your list
- `//pg all free <gem>` the campaign's free gem of the day
- `//pg again`, `//pg stop`, `//pg list` (every gem and its names), `//pg who` (everyone's merits and gems)

Gem names, bosses, battlefields, the old addon's short names (`aahm`, `dm`, `cod` ...) and numbers 0-26 all work.

## The window

`//pg`, or walk up to the NPC. It closes when you walk away.

- Click gems, press Buy. Each tile shows how many of your characters hold that gem.
- **Everyone** or **Just Me**; right-click Just Me to choose which characters get them.
- **Merits** or **Free Box**.
- **Monthly**, at the top: this month's objective. Click it to set the objective (for whoever you're buying for) and pick its gem.
- Merits turn yellow under 30 and red under 10.
- Drag it anywhere, Ctrl + mouse wheel resizes it, Esc closes it.

**Options:** opening at the NPC, walking up, sounds, the backgrounds, moving models (off to start), 31 themes. Each one is a switch: `//pg auto`, `walk`, `sound`, `backgrounds`, `models`, `theme <name>|next|prev`, `size <60-200>`, `center`.

## Good to know

- Nobody buys a gem they already hold, can't afford or haven't unlocked: that's read from the NPC's own menu. The window you typed in gets one summary.
- Characters within 30 yalms walk up by themselves (`//pg walk` turns that off).
- **Free Box** (during a Phantom Gem Campaign): take one gem from the Phantom Gems Box by hand, once, with the addon loaded. It notes how the box's menu is answered, for all your characters. Each town's box is learned separately.
- The monthly objective is read from the game's own files, so it changes with the game's update. The files are only read. Setting it sends the same request the Records of Eminence menu does; one that's set or done already is left alone, and nothing is removed if the list is full.
- Settings are per character. `//pg sync` copies the window's place, size and looks to your other characters.
- `//pg demo` shows made-up characters. `//pg unstick` if a character can't move or act after a menu.
- Attack frames are taken out of `anim.pack` into the `anim` folder the first time they're wanted.
- `//pg retire` renames the old PhantomGem's folder to PhantomGemOLD. `//pg updates off` stops the new-version message.

It sends the same requests the NPC's menu does. Like any Windower addon it's against Square Enix's terms in principle: use it at your own risk.

Need help? Discord: @Draylo

## Drawn On The Graphics Card

Its window is drawn on the graphics card by Easel, which comes with the addon (`easel.lua` and `libs/v11-easel.dll`). There's nothing to set up, and if it can't start, Windower draws the addon as before.

* `//easel off phantomgemplus` goes back to Windower's drawing, `//easel on phantomgemplus` turns it on again.
* If Windows says `v11-easel.dll` is in use when you unzip an update, choose Skip: it's the same file.

Source: the `easel` branch of github.com/Draylo-Azure/FFXI-Windower-Addons. Its hook in the game's frame is from [nui](https://github.com/jintawk/nui) by jintawk (BSD 3-Clause, see `libs/LICENSE_nui.txt`).
