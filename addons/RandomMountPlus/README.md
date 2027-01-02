# RandomMountPlus (//rm)

Your mounts in a window, for Windower 4. By Draylo, based on RandomMount by Xurion of Bismarck.

**Install:** unzip `RandomMountPlus.zip` into `Windower/addons/`, then `//lua load randommountplus`. If the old RandomMount is still in your addons folder, it asks once: `//rm retire` unloads it and renames its folder to RandomMountOLD so it can't be loaded by mistake (`//rm retire undo` puts it back, `//rm retire no` stops the question). It tells you in chat when a newer version is out (`//rm updates off` turns that off).

* **My Mounts**: every mount with its own picture (drawn from the game's own model of that mount). Owned ones first;
  ones you don't have yet are faint. Each card shows how often you called it, and Fav Here / Blocked / Music.
* Pick a mount: **Ride It** (this character) or **Everyone Ride It**, **Picked At Random** on or off (the block list),
  **Music** while riding it (pick from the list, or the game's own), and its **Favourite Areas** (Add Area..., x to remove).
  Random picks in a favourite area use that area's favourites.
* **Collection**: every character's mounts (Everyone: how many have each; click a character: what they have and what
  they're missing), and how many times each was called.
* **Random: Everyone** puts every character on a random mount, each a different one (or all the same: the button beside it).
* Right-click a mount or the window for more. Drag any time, Ctrl + wheel to resize, 31 themes, //rm demo for pictures.
* Per character (data/<Name>.lua). Favourites, blocks, music and options set in one window go to all your characters;
  //rm sync (or //adm sync) copies the look too.
* The music is changed on your screen only: nothing is sent to the game but the /mount and /dismount you ask for.

Commands: //rm (everyone on a random mount; riding: everyone gets off), //rm setup (the window), //rm songs <mount> (the window, at that mount's music), //rm <mount> (moog, mog, pot, chair... part of the name works), add "here" for this
character only, //rm off, //rm fav <mount>, //rm block <mount>, //rm music <mount> <song>|off, //rm help.

Pictures: rendered from the game files with the FFXI model renderer (pics/). Song names: setbgm (Seth VanHeulen).

## Drawn On The Graphics Card

Its window is drawn on the graphics card by Easel, which comes with the addon (`easel.lua` and `libs/v11-easel.dll`). There's nothing to set up, and if it can't start, Windower draws the addon as before.

* `//easel off randommountplus` goes back to Windower's drawing, `//easel on randommountplus` turns it on again.
* If Windows says `v11-easel.dll` is in use when you unzip an update, choose Skip: it's the same file.

Source: the `easel` branch of github.com/Draylo-Azure/FFXI-Windower-Addons. Its hook in the game's frame is from [nui](https://github.com/jintawk/nui) by jintawk (BSD 3-Clause, see `libs/LICENSE_nui.txt`).
