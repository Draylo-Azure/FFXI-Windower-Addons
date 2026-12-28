# Easel

Draws the texts and pictures of our Windower addons on the graphics card, all in one go, instead of Windower drawing each one by itself. The addons themselves don't change.

* Each addon loads `libs/easel.lua` itself, with one line before its first `require`: `pcall(require, 'easel')`. Without Easel that line does nothing and Windower draws the addon. (`libs/texts.lua` and `libs/images.lua` have the line too. A Windower update may replace those two; the addons don't need it there.)
* `libs/easel/addons.txt` is the list of addons it draws. Any other addon is left alone.
* `libs/easel/v11-easel.dll` is the engine (source in `libs/easel/src`). Its hook in the game's frame is UiHook from jintawk's nui (github.com/jintawk/nui, BSD 3-Clause), pictures are read by stb_image.

    //easel                      how it's doing, and which addons it draws
    //easel off | on             all of them: back to Windower, or on again
    //easel off <addon> | on <addon>
    //easel list
    //easel reset                try again after it turned itself off

If the game stops twice while this is starting, it stays off by itself until //easel reset.

## Putting It In An Addon That Is Shared

Whoever downloads the addon needs nothing else when these are in its folder:

* `easel.lua` (from `addons/libs`), beside the addon's own file
* `libs/v11-easel.dll` and `libs/LICENSE_nui.txt` (from `addons/libs/easel`)
* the line `pcall(require, 'easel')` before the addon's first `require`

An addon can put its pop-ups on a layer over its own window, where they cover the words under them: `local front = require('easel').layer()` before `texts` and `images` are loaded, then `front(texts.new, ...)` and `front(images.new, ...)`. It's nil when Windower draws the addon (AzureBook does it this way).

However many addons bring a copy, the first one loaded does the drawing for all of them. Without the Easel addon, `//easel off <addon>`, `//easel on <addon>` and `//easel reset` are answered by the addons themselves.

`layer('under')` is the other way round: what's made that way lies under the rest. `lift()` is for windows that use the same pieces again and again: `local lift = require('easel').lift()`, then `lift({a text, an image, ...}, 'menu')` each time the window is laid out; those lie over the rest until they aren't on the list anymore. An addon can use one of the three.

## Source

This branch holds the source only.

* `src/easel.cpp`: the engine, which draws the texts and pictures.
* `src/FrontHook.h`: the late hook. It draws after Windower, and falls back to nui's place in the frame when Windower's code isn't the one it knows.
* `src/UiHook.h`: from nui, unchanged (ABI 2, revision 1). Easel only registers as a client.
* `easel.lua`: puts the engine's functions in place of `windower.text` and `windower.prim`.
* `build.sh`: builds `out/v11-easel.dll` (32-bit, MinGW-w64).
