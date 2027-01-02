HideStatus - a pack for XIPivot that hides the game's own small status icons
============================================================================

SINCE BUFFBAR 1.14.0 YOU NORMALLY DON'T NEED THIS: BuffBar hides the game's icons by itself.
It's here for when that can't work, right after a game update for example. Had it on already?
//pivot r HideStatus, then zone or restart.

WHAT IT IS FOR

The game draws its own row of small status icons in the top-left corner. A Windower addon
can only draw ON TOP of the game; it can't remove anything the game draws. So when BuffBar
shows your buffs bigger, or somewhere else, the game's small icons are still there underneath
or next to it.

The pictures for those icons come from one game file, ROM\119\57.DAT. In this copy every
picture is empty (fully see-through). Nothing else is changed: the same 640 icons, the same
names and descriptions, so the game works exactly as before. It still "draws" the icons,
there's just nothing to see, and BuffBar's icons are the only ones on screen.

XIPivot (by Heals, github.com/HealsCodes/XIPivot) loads the file from this folder instead of
the game's own, so nothing in your game install is changed. Remove the pack and the game's
icons are back.

You don't have to use it. Without it, type //bb gameicons once and keep BuffBar at its
starting spot and size (//bb snap): it then sits right over the game's icons and covers them.


SETUP

1. Install XIPivot if you don't have it: github.com/HealsCodes/XIPivot (Releases page).
2. Copy this whole HideStatus folder into:
       Windower\addons\XIPivot\data\DATs\
   so you have:
       Windower\addons\XIPivot\data\DATs\HideStatus\ROM\119\57.DAT
3. In game, type:
       //pivot a HideStatus
4. In the game: Menu > Config > Misc > Icon Type: 2. This pack only hides the Type 2 icons,
   so on Type 1 the normal ones still show.
5. Zone (or restart the game). The game reads this file when it loads it, not straight away.

If you already use another icon mod (XiView, FFXI Icons HD...), HideStatus must come
FIRST, or the other mod's icons win. Open Windower\addons\XIPivot\data\settings.xml and put
HideStatus at the start of the overlays line, for example:
       <overlays>HideStatus,XI-View,FFXI-HD</overlays>
then restart the game.


STILL SEE THE GAME'S ICONS?

1. Check Icon Type is 2 (Menu > Config > Misc). This is the usual reason: XIPivot can be
   working fine, and on Type 1 the game never opens the file this pack replaces.
2. Zone once. If they're still there, close the game completely and start it again.
3. If you use another icon mod, check HideStatus comes first (see above).


GOOD TO KNOW

- The same pictures are used in the game's buff menu and, if you turned on Party Icon
  Display in the game's config, in the game's own party list. Those are see-through too.
  (XivParty and BuffBar use their own pictures, so they're not affected.)
- IMPORTANT: turn off the game's own status timers (Config > Misc. 3 > Timer Display: Off).
  With the icons hidden, the game would still write its timer numbers where its icons used
  to be. BuffBar shows the times itself (from the same server data, so nothing is lost).
  If you can't turn them off, //bb covers puts small dark covers over them instead.


TO UNDO

       //pivot r HideStatus
then zone (or restart), and in BuffBar:
       //bb gameicons
       //bb snap
