# XivParty
A party list addon for Windower 4.

Shows party members' HP/MP/TP, main job, sub job and current buffs. Buffs can be filtered and are sorted debuffs before buffs for easier visibility. Distance to party members is indicated by dimming HP bars when out of casting or targeting range.

![Screenshot](https://i.imgur.com/ZVwmwCW.jpg) ![Screenshot2](https://i.imgur.com/58j2zMk.jpg)

## This version (Draylo's changes)
This is Tylas's XivParty 2.1.0 with these changes. The original is at https://github.com/Tylas11/XivParty.

* **Drag anytime:** click and drag the party list to move it, no setup mode needed. A quick click still targets a party member. Hold CTRL while dragging for grid snap, CTRL + mouse wheel to resize.
* **Party actions:** a line above each member's MP bar shows what they're doing: spell or item in progress (white), finished spell, ability or weapon skill (gold), interrupted (red). Colors and position are under `<txtAction>` in `layouts/xiv.xml`.
* **Bar colors:** HP salmon red, MP green, TP blue in the `xiv` layout (alliance bars too).
* **Per-character settings files** (`data/settings_<name>.xml`), so several game windows never overwrite each other's positions. Your old `settings.xml` values are copied over the first time each character loads.
* **AF helmet job icons:** each zone, job icons become one of that job's Artifact, Relic or Empyrean helmets, pulled from your own game files. Delete `afhelmets.lua` to keep the normal icons.
* **`//xp showcase`:** a sample full party of Blue Mages for screenshots. Type it again to go back.
* **Job moogles:** `//xp moogles on|off` shows an animated moogle wearing the job's Artifact hat as each job picture.
* **Your own job pictures:** `//xp jobpictures own` shows pictures of your choice, such as icons from another game: put `WAR.png`, `MNK.png`, `WHM.png`... (or .bmp, any size) in `XivParty\data\jobicons`, a folder updates never touch. `//xp jobpictures framed` shows them in the coloured box with the frame, `moogles` and `helmets` go back. A job without a picture keeps its moogle or helmet. Also in `//xp menu`, Look tab.
* **Solid cover box:** `//xp solid on|off` puts the list on a solid, see-nothing-through box, so it can sit right over the game's own party list. `//xp cover` moves it into the lower right corner over the game's list in one go (solid box on, buffs on the left, list grows upward).
* **Box themes:** `//xp theme <name>|next|prev` picks the solid box's colours from 31 themes. It is also on AddonManager's `//adm theme` list.
* **Buffs on the left:** `//xp buffs left|right` puts the buff icons on the left of the list, growing outward, so the list can sit against the right edge of the screen. On the `ffxi2` layout, which is made with the buffs on the left, `//xp buffs right` moves them past the list's right edge.
* **Buff boxes:** each member's buff icons sit in a see-through box that grows with how many buffs they have. `//xp buffbox on|off`, `//xp buffbox <0-100>` for its opacity, `//xp buffbox attach on|off` to join the boxes onto the solid box like tabs, `//xp buffbox theme <name>|next|prev|same` for their own colours (same = match the solid box).
* **Buff icons from where you like:** `//xp icons pack` uses your icon pack through XIPivot for every buff (in XIPivot's order; see-through packs like BuffBar's HideStatus are skipped), `//xp icons own` uses your own pictures in `XivParty\data\icons\<buff id>.png` (or .bmp), a folder updates never touch, and `//xp icons xivparty` goes back to XivParty's own. A buff the chosen place doesn't have uses XivParty's own picture.
* **Buff timers:** `//xp timers on` puts a small countdown on each buff icon, like the game's own: minutes in white, the last minute in yellow seconds, red under 10. `//xp timers all|only` and `//xp timers add|remove <name>` choose which buffs get one (a spell name works: "Protect V" adds Protect); `//xp timers corner|above` where it sits. The game only sends each character its own buff timers, so each window running XivParty shares its own with the others: every character you multibox shows real timers, other party members show none. Timers show on buffs with up to 6 hours left (like a capacity point bonus); the game's "no time limit" buffs show none.
* **New buff icons:** buffs the icon pack doesn't cover (it ends at 639, and a few entries are a placeholder, e.g. the new Limbus buffs) use the real icon from your own game files, pulled once into `assets/buffIcons/game/`.
* **Party actions with the buffs on the left:** all start at the same spot above the TP bar; the solid box is a little longer so even the longest action names fit.
* **Solo:** on your own, the box is taller (always covering the game's target box), the job picture doubles, and a target line shows your target's name (coloured like the game's: unclaimed, yours, someone else's), distance (white in melee reach, grey further), ID and HP. It shows what you're picking with the cursor, else your target, else the monster you're fighting. Everything else squeezes slightly so the box keeps its width. `//xp solo on|off`.
* **Target tab in a party:** while you have a target, a small tab on the box's top border at the right shows its name, distance, ID and HP, in the box's theme.
* **Two in the party:** the box reaches a little higher so the game's target box doesn't peek out above it.
* **`//xp cover target on|off|<height>`:** in a party, grow the box upward to hide the game's target box while you have a target. **`//xp menuroom on|off`:** step aside for game menus' info boxes (off by default; the game also counts its target window as a menu).
* **Trusts:** a trust in the party shows its own animated head and chest, moving in its idle pose, instead of a job moogle (122 trusts, from the game's own models). `//xp trusts on|off`.
* **`//xp portraits big|small`:** in a party, big portraits in place of the small job pictures, framed in the box's theme colour (the party leader keeps the gold ring). Rows get taller to fit; the solo card keeps its own picture.
* **`//xp release trusts`:** releases all your trusts at once (also `//xp disband` or `//xp dismiss`). `//xp release <name>` releases just one; the start of the name is enough, e.g. `//xp release babban`.
* **Your other characters' jobs:** each game window shares its own character's job, so your other characters' rows show their job and moogle right after a reload instead of waiting for the game's next party update.
* **Party leader:** the leader's job picture gets a pulsing gold border. The leader is read from the game all the time, so it shows straight after a reload. `//xp leaderglow pulse|steady|off` makes it hold still or turns it off (also in `//xp menu`, Look tab).
* **`//xp anon`:** shows everyone as Player1, Player2... for videos and screenshots. Not saved; type it again to go back.
* **Settings window:** `//xp menu` opens a window with every size and look setting, picked from lists in four tabs (Bars, Text And Rows, Look, More): bar length and thickness, space between the bars, number, name, job text and action sizes, longest name, row height, job picture and buff icon size, theme, solid box, portraits and more. Point at a setting to read what it does; drag the window anywhere, CTRL + mouse wheel to resize it. Every change shows at once and is saved for that character; Preview Party shows a made-up full party to try it on.
* **Compact mode:** `//xp compact on|off` stacks HP, MP and TP under each name, with the numbers beside them, for a list little more than half as wide. On the `ffxi2` layout it also brings the TP bar, the distance, the job letters and the party actions, which that layout doesn't show otherwise. Each member's distance shows under their job picture instead of the job letters while distance numbers are on (the window's Bars tab, Under The Job Picture, brings the job back). Not for the mirrored layout.
* **Under the job picture on `ffxi2`:** that layout shows no distance and no jobs, so `//xp under distance|job|none` puts one of them under each job picture, with the rows a little taller (also in the Settings window's Bars tab; nothing by default).
* **`//xp look <setting> <value>`** sets the window's sizes by typing (`barwidth`, `barheight`, `barspace`, `valuesize`, `namesize`, `namechars`, `jobsize`, `actionsize`, `rowextra`, `iconscale`, `buffsize`); `//xp look reset` puts every size back. The layout files are never changed.
* **`//xp sync`:** copies this character's whole party list look (sizes, layout, position, theme, buffs) to your other characters running XivParty, no other addon needed. Also a button on the Settings window's More tab. Several quick changes in the window, and resizing with the mouse wheel, are saved and redrawn once, a moment after the last one.
* **Distance numbers on by default:** each member's distance shows as a number from the start (`//xp range off` hides it, `//xp range 10 20` for markers instead). The Settings window's More tab picks numbers, markers or off, and the number size.
* Party buffs show straight after a reload, and the list does less work each frame (less lag with a full party).
* Fixed a typo that reset a custom bar color after HP went back above 75%.

## Installation
* Download the [latest release](https://github.com/Tylas11/XivParty/releases) and extract it to Windower4/addons
* Load using "//lua load xivparty" in the chat window
* To load the addon automatically when the game starts, edit Windower4/scripts/init.txt and add "lua load xivparty" at the end
* RECOMMENDED: Download and install the free font "[Grammara](https://www.fontspace.com/grammara-font-f4454)" for a more authentic FF14 look of the numbers (restart Windower afterwards, or it won't find the newly installed font)

## Commands

| Command                 | Action                                                                                         |
| ----------------------- | ---------------------------------------------------------------------------------------------- |
| //xp filter add [ID]    | Adds filter for buff with specified ID.                                                        |
| //xp filter remove [ID] | Removes filter for buff with specified ID.                                                     |
| //xp filter clear       | Clears all buff filters.                                                                       |
| //xp filter list        | Shows list of all current filters in log window.                                               |
| //xp filter mode        | Switches between blacklist and whitelist filter mode (both use same filter list).              |
| //xp buffs [name]       | Shows list of currently active buffs (and IDs) for a party member. Omit name to see own buffs. |
| //xp range [near] [far] | Shows a marker for each party member closer than the set distances. "off" or "0" to disable.   |
| //xp range num          | Shows distance as numeric values, disables near/far markers.                                   |
| //xp range size [4-16]  | Shows those numbers at this size. "default" goes back to the layout's size.                    |
| //xp customOrder        | Toggles custom buff order (customize in bufforder.lua).                                        |
| //xp hideSolo           | Hides the UI while solo.                                                                       |
| //xp hideAlliance       | Hides alliance party lists.                                                                    |
| //xp hideCutscene       | Hides the UI during cutscenes.                                                                 |
| //xp mouseTargeting     | Toggles targeting party members using the mouse. Disabling allows click through.               |
| //xp swapSingleAlliance | When only one alliance party exists, its members will be shown in the 2nd alliance list. Prevents a gap when party lists are stacked in the same order as the original game UI. |
| //xp alignBottom        | Expands the party lists from bottom to top.                                                    |
| //xp showEmptyRows      | Shows empty rows in partially filled parties. `party` = only in a party: one row while solo.   |
| //xp job                | Toggles job specific settings for current job. Settings changes to range or buffs will only affect this job. |
| (mouse)                 | Click and drag the party list anytime to move it (a plain click still targets). Hold CTRL while dragging for grid snap, CTRL + mouse wheel to scale. Saved per character. |
| //xp setup              | Toggles setup mode showing a full alliance of fake party members. Move the UI via drag and drop, hold CTRL for grid snap. Use mouse wheel to scale the UI. |
| //xp layout [file]      | Loads a UI layout file from the XivParty/layouts directory.                                    |

## Range Indication
The distance to party members is indicated by dimming their HP bars in two stages: out of standard casting range (~20.8) and out of targeting range (50).

There is also a customizable range indicator useful when casting aoe buffs. Set a near and an optional far distance with the "range" command. A filled icon (near) or a hollow icon (far) will appear below the HP bar of any party member in range. The main player will always have the icon displayed when the feature is active. Set the range to "off" or "0" to disable. Alternatively set "range num" to show party member distances as numeric values. This will disable the near / far markers. If the numbers are too small, "range size 10" makes just them bigger (4 to 16, "range size default" to go back).

## Buff Filters
When the UI gets too cluttered with buff icons, you can set filters to only show or hide certain buffs. Use the command "filter add [ID]" to add a buff to the filter list. The buff IDs can be found in bufforder.lua or in-game using the "buffs" command, which shows the current buff IDs of a party member. The filter list works in "blacklist" mode by default, meaning any added buffs are hidden. You can switch the mode to "whitelist" to only display buffs that are on the filter list instead. Filters can also be set up separately for each job, see below for details.

## Custom Buff Order
By default buffs are sorted debuffs first, then buffs by various categories. This can be disabled to revert back to the game's original order, which is sometimes random and based on when the buff was added to the game.

You can customize the sorting order by editing the file bufforder.lua. Just reorder the lines of the list. Do not change the IDs. The name strings are not used by the addon and are only there for readability. Save the file as UTF-8 without BOM or ANSI (however this will destroy the Japanese translations).

## Job Specific Settings
Can be toggled separately for each job using the "job" command. While on a job with enabled job specific settings, the following commands will only affect the settings of that job: range, filter, customOrder. Switching jobs will automatically apply a job's specific settings, or the global settings when none present or disabled.

## Hiding the UI
The UI can be automatically hidden in certain situations: while you are not in a party (solo) or during cutscenes. This behavior can be configured using in-game commands. The UI is always hidden while zoning. 

In addition, you can hold down the "End" key on your keyboard to temporarily hide the UI. This can be useful while reading the expanded chat log, currently there is no way to detect the expanded log to hide automatically. This hotkey can be changed to any other key by manually setting the "hideKeyCode" parameter in your data/settings.xml to the desired [DirectInput key code](https://learn.microsoft.com/en-us/previous-versions/windows/desktop/bb321074(v=vs.85)).

## Creating Custom Layouts
Layouts consist of XML files in the XivParty/layouts directory and image files in XivParty/assets. Values defining positions, sizes, image paths, fonts and colors of various UI elements can be set in the XML files, so editing the LUA files should not be necessary to customize the look of the UI. Alliance party lists can have a different layout than the main party, if a second XML file with the name suffix "_alliance" is present (e.g. myLayout.xml + myLayout_alliance.xml).

### Layout Structure
The UI is made up of individual image and text primitives, which are logically grouped into UI elements. All UI elements are part of a hierarchical structure. For example a HP bar consists of five images and a text. The HP bar is part of a list item (representing one party member), which itself is part of the whole party list. The position and scale of every UI element is relative to their parent element and the parent's position and scale affects all child elements. This has the benefit of being able to position whole groups of images and texts by only adjusting the coordinates of a common parent. The hierarchy in the XML represents the logical hierarchy of the UI elements, but does not define it.

All UI elements support the following parameters:  
> - **enabled**: When set to false, the UI element and all its children will not be displayed. This also disables background updating to save resources. Alternatively, remove the whole XML node of an element to disable it.  
> - **pos**: X and Y position (comma separated, float), relative to the parent element.  
> - **scale**: Horizontal and vertical scale (comma separated, float), relative to the parent element.  
> - **zOrder**: Sets the ordering of elements in the context of their parent (integer). Low values will place elements below ones with higher values. Due to a Windower limitation, z-order for images and texts are handled separately. This means that texts will always be above images, but elements of the same type can be ordered using this parameter.  
> - **snapToRaster**: When true, the screen coordinates of the element will be rounded down to align with the pixels on the screen. This can help images and fonts to appear less blurry when scaled. However, since the positions are slightly changed while scaling, gaps can appear when an element is made up of multiple aligned images. For stacked elements like HP bars, it is recommended to make all image assets of the same size to prevent such alignment issues.  

In addition, primitives also have the following parameters.

Image parameters:  
> - **path**: Path to the image file, relative to the addon's directory.  
> - **size**: Width and height of the image (comma separated, float). This should be set to the original image's size in pixels, but can have different values to scale the image (in addition to the scale parameter).  
> - **color**: Image color as a hexadecimal color code in the format #RRGGBBAA (red, green, blue, alpha). Should be set to white (#FFFFFFFF) to preserve the original image file colors.  

Text parameters:  
> - **font**: Font name to be used for the text. Can be any system installed font. When the specified font is not found, "Arial" is used as a fallback.  
> - **size**: Vertical font size in pixels, subject to scale.  
> - **color**: Font's fill color as a hexadecimal color code in the format #RRGGBBAA.  
> - **stroke**: Stroke (outline) color as a hexadecimal color code in the format #RRGGBBAA.  
> - **strokeWidth**: With of the outline in pixels, subject to scale.  
> - **alignRight**: Set to true to make the text right-justified instead of the default left. This will change the position origin to top-right.  
> - **maxChars**: Maximum number of characters to display. Longer texts will be cut off by replacing the last allowed character with an ellipsis (three dots). Set to 0 to allow unlimited characters.  
> - **short**: Zone text only: display shortened zone name instead of full length one.

### Party List
The party list is the root UI element. It positions a party list item for every party member in a grid, which is configurable in the layout.

Parameters:
> - **rows**: Number of rows in the party list (integer).
> - **columns**: Number of columns in the party list (integer).
> - **rowHeight**: The height of a row. Affects list item positioning, mouse interaction and sizing of the background image.
> - **columnWidth**: The width of a column. Affects list item positioning and mouse interaction.

When adjusting the grid dimensions, it can be helpful to temporarily visualize the list items by editing uiListItem.lua and setting the local isDebug variable to true. The draggable area of the whole party list can also be shown in this way by editing uiPartyList.lua.

### Background
Consists of a fixed top and bottom image, and a center (mid) texture that repeats vertically when the party list resizes. When using repeating patterns, make the mid texture height as low as possible, as it can only repeat in full height steps and will be slightly compressed in between.

### Status Bars
The HP/MP/TP bars are three stacked images: imgBg (background), imgBar and imgFg (foreground). The glow effect consists of a center part which is horizontally scaled (imgGlow) and a fixed image to cap off both sides (imgGlowSides). When creating custom assets, it is recommended to use a foreground image that vertically overlaps the bar image by at least one pixel. This reduces aliasing and scaling artifacts between the bar and its frame. The bar image must not have any empty transparent space on the left and right sides, or horizontal scaling will not look good when the bar's value changes.

Parameters:  
> - **hideOutsideZone**: When true, the status bar is hidden while the party member is not in your current zone.  
> - **hpYellowColor**: HP bar only: color of the text when HP falls below 75%.  
> - **hpOrangeColor**: HP bar only: color of the text when HP falls below 50%.  
> - **hpRedColor**: HP bar only: color of the text when HP falls below 25%.  
> - **tpFullColor**: TP bar only: color of the text when TP is at or above 1000.  

For the HP/TP based color changes, there are also optional equivalents that change the bar color with a similar naming scheme (e.g. **hpRedBarColor**).

Bar parameters:
> - **animSpeed**: Speed of the bar animation in percent per frame (float, range 0 to 1). This is a multiplicator applied to the remaining distance the bar has to travel. The higher the value, the faster the animation. When set to 1, the bar will move instantly without animation.

### Buff Icons
Buff icons are placed in a grid, defined by the **numIconsByRow** parameter (see below). The game supports a fixed maximum of 32 buffs per character.

Parameters:
> - **path**: Path to directory where buff icons images are located. Images must follow naming pattern: [buff-ID].png (e.g. 123.png)
> - **numIconsByRow**: Maximum number of icons displayed per row (comma separated list, integer). E.g. three rows with 8 icons each would be "8,8,8,". Due to a Windower limitation, when using a single row, add a zero as a second row to prevent a warning message (e.g. "16,0"). When a player has more buffs than the sum of all rows, the remaining buffs will be cut off.
> - **offsetByRow**: Offset each row by this many icon widths to the right (comma separated list, integer). This list must have the same number of entires as the numIconsByRow parameter.
> - **spacing**: Horizontal and vertical distance between each icon (comma separated, float).
> - **alignRight**: When true, icons will extend from right to left (the overall buff position origin will change to top-right).

### Job Icons
Consist of five stacked images (front to back): frame, icon, gradient, background and highlight. The background image color is set in code based on the job's role and can be customized in the layout. Job roles can be changed or added in jobs.lua, when adding new roles also add a color entry with the same name in the layout. 

Parameters:
> - **path**: Path to directory where job icons are located. Images must follow the naming pattern: [3-letter-job].png (e.g. smn.png)
> - **colors**: List of background colors for each job role.

## Acknowledgments
* SirEdeonX (xivbar) - early prototype based on xivbar's code
* KenshiDRK (partybuffs) - buff packet code and buff icons
* Windower - buff listing for custom ordering feature

## Drawn On The Graphics Card

Its window is drawn on the graphics card by Easel, which comes with the addon (`easel.lua` and `libs/v11-easel.dll`). There's nothing to set up, and if it can't start, Windower draws the addon as before.

* `//easel off xivparty` goes back to Windower's drawing, `//easel on xivparty` turns it on again.
* If Windows says `v11-easel.dll` is in use when you unzip an update, choose Skip: it's the same file.

Source: the `easel` branch of github.com/Draylo-Azure/FFXI-Windower-Addons. Its hook in the game's frame is from [nui](https://github.com/jintawk/nui) by jintawk (BSD 3-Clause, see `libs/LICENSE_nui.txt`).
