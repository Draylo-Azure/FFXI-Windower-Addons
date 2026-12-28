# PeculiarFoes

A Windower 4 addon for FFXI's monthly **Peculiar Foes** objectives (Records of Eminence > Other > RoE Quests 4). Click a foe and it sets the objective, shows how to get there, and points you to the Peculiar Footprints with an arrow. When you finish one, it moves on to the next by itself.

![PeculiarFoes](preview.png)

## What it does

- **All 15 foes in one panel.** Finished ones are dimmed, and the one you're tracking glows.
- **One click to set the objective.** It sets the RoE objective on that character and on every other character running the addon (multibox friendly). The other windows each wait a moment, so they don't all send at once.
- **Tracker.** Shows the foe (animated), its zone and map square, and the quickest way there.
  - Outside the zone, it tells you which zone to go to.
  - In the zone, an arrow turns with your character and shows the distance and direction to the footprints, for example "243 yalms NE". The footprint positions are built in, so the arrow works from anywhere in the zone, not only once the footprints have loaded.
- **Big map.** Double-click the small map for the whole floor in a big window beside the panel, with you and the footprints marked as you move. Scroll over it to make it bigger or smaller (remembered per character). It stays open, also when you zone out and back, until you double-click it.
- **Short routes.** In "Getting there", HP is Home Point.
- **Auto next.** When an objective completes, each character marks it done and sets its own next unfinished foe a few seconds later. After all 15, it reminds you to see Elijah (Upper Jeuno F-6) for the Voracious Psyches.
- **Party view.** Every character in your party running the addon shows its progress, one pip per foe. A character's name glows for a moment when it finishes one.
  - **Who counts as your party** (`//pfoes link`): by default only characters in your in-game party or alliance. A character that leaves the party is on its own: it doesn't show in the others' Party list, and setting a foe on one doesn't reach the other. `link view` keeps the list to your party but still sets foes on every window; `link all` links every game window running the addon, whatever the party.
- **Full RoE list?** If all 30 slots are used, it warns you and opens a list beside the panel with your objectives and their progress, emptiest first. Click one twice to remove it, and the foe is set straight away.
  - **Pick for any character from one window.** If several characters' lists are full, the list has a tab for each of them, on every window. Pick an objective on someone's tab and that character removes it and sets its foe, so you don't have to switch windows. There's no main window: only the character you picked for acts on it.
- **Out of the way while you fight.** When your party has the foe claimed, the panel folds to its title bar. The kill opens it again for the celebration, and it stays open to point you to the next foe. If the claim is lost without a kill, it opens again after a few seconds.
- **Completion chime.** A short sound plays when a foe completes, along with a pulse and a gold ring on its pip in the party view. The sound is `snd/complete.wav`: swap that file for any WAV you like.
- **Show only what you want.** Turn off the foe's picture, the map and arrow, or the Party list. Or use **simple** mode: just the title bar with your progress, while the next foe is still set by itself after each kill and your party still links. Each character has its own choice, and Sync copies it.
- **Drag it anywhere.** Click the title to fold the list away and keep just the tracker.

## Install

1. Put the `PeculiarFoes` folder in `Windower/addons/`.
2. In game: `//lua load peculiarfoes`. Load it on each character you want it on.

You need the objectives unlocked first: talk to Elijah in Upper Jeuno (F-6) as you progress The Voracious Resurgence.

## Commands

`//pfoes` (or `//peculiarfoes`)

| Command | What it does |
|---|---|
| `//pfoes` | Show or hide the panel |
| `//pfoes set <1-15>` | Set that objective on every character and track it |
| `//pfoes next` | Set the next one that isn't done |
| `//pfoes track <1-15>` | Only point the tracker, set nothing |
| `//pfoes done <1-15>` / `undone <1-15>` | Fix the done marks by hand |
| `//pfoes scan` | Read what's done from your Records of Eminence (it also does this by itself) |
| `//pfoes anon` | Invented names in the Party list, for screenshots and videos (this window only; again to switch back) |
| `//pfoes reset` | Clear the done marks (new month) |
| `//pfoes auto on\|off` | Set the next objective after a completion (default on) |
| `//pfoes demo` | Play the kill celebration, chime and pip pulse on the tracked foe, without changing anything (for checking the look and sound, or videos) |
| `//pfoes size <0.5-2>` | Panel size (or hold Ctrl and scroll the mouse wheel over the panel) |
| `//pfoes sync` / `sync off` | Same as the *Sync* button in the title bar (off by default): the other characters copy this panel's size, position and open sections, and follow it when you move or resize it |
| `//pfoes link party\|view\|all` | Who counts as "with you": your in-game party (default), party list only, or every window running the addon |
| `//pfoes picture on\|off` | Show or hide the foe's picture (it still shows for the kill celebration) |
| `//pfoes map on\|off` | Show or hide the map, arrow and distance |
| `//pfoes party on\|off` | Show or hide the Party list (same as the *Party* button) |
| `//pfoes simple on\|off` | Just the title bar. The next foe is still set by itself and your party still links. Click + to look |
| `//pfoes ids` | Show the objective IDs it uses |

## How it sets objectives

It sends the same request the in-game RoE menu sends when you pick an objective, and nothing else. The objective IDs are built in. The first time it sets each one, it checks the game's own message ("You have undertaken Peculiar Foes V (M)."), and if the game names a different objective, it removes it again and asks you to set that one once by hand.

## Notes

- **Monthly reset:** done marks don't clear by themselves at the version update. Use `//pfoes reset`. Setting a foe the game accepts also clears its mark.
- **Multibox safe:** each character keeps its own small file in `data/`, so windows never overwrite each other. Characters talk to each other through Windower's own link between your game windows on the same PC. Nothing is sent to other players.
- **Terms of service:** like all Windower addons, this is against Square Enix's terms of service in principle. Use it at your own risk.
- **Built with AI help:** written with Claude and tested on my own multibox setup. Bug reports are welcome.

## Credits

- Footprint positions and objective names: [LandSandBoat](https://github.com/LandSandBoat/server) (GPL-3.0).
- Routes: [BG-Wiki](https://www.bg-wiki.com/ffxi/Category:Records_of_Eminence).
- Monster renders and panel art: Draylo.
- Thanks to the Windower team.

### Between months and breaks

- When your Voracious Psyche arrives, the panel shows "Monthly objectives complete" for a few seconds, then hides itself until the next monthly update. It comes back as the title bar when the new round starts, or type `//pfoes` to bring it back sooner.
- At the next monthly update it comes back as the title bar (never the full panel by itself), tracking I. Click + to open it.
- **Hide** (on the folded bar): hides the panel completely until the next monthly update, when it comes back as the title bar. `//pfoes` brings it back sooner.
- **Auto** (on the folded bar, off by default): keeps the panel folded except in your current foe's zone, or Upper Jeuno while Elijah is waiting. Click + to open it anyway until you next zone.

## Drawn On The Graphics Card

Its window is drawn on the graphics card by Easel, which comes with the addon (`easel.lua` and `libs/v11-easel.dll`). There's nothing to set up, and if it can't start, Windower draws the addon as before.

* `//easel off peculiarfoes` goes back to Windower's drawing, `//easel on peculiarfoes` turns it on again.
* If Windows says `v11-easel.dll` is in use when you unzip an update, choose Skip: it's the same file.

Source: the `easel` branch of github.com/Draylo-Azure/FFXI-Windower-Addons. Its hook in the game's frame is from [nui](https://github.com/jintawk/nui) by jintawk (BSD 3-Clause, see `libs/LICENSE_nui.txt`).
