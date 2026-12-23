# Interface

What you see on the screen and how you reach it. Versions are on the [front page](../../README.md#our-mods).

## [RVF UI](RVFUI)

Our own Lua UI framework (RVF UI): Skills, Health (with RVF Body's Body and Implants and genetics as pages inside it) and Map notes tabs, HUD pieces (moodles, XP feed, minimap with a compass ring and the street and town under it, compass strip, warning arcs, one RVF HUD settings window with a page for each) and `RVFUI.registerTab` for other RVF mods to add tabs or pages inside a tab. In first and third person its tabs sit on Viewpoint - Interface's own screen through Interface's public `ViewpointUI.Hub.register`; in isometric view in its own NeatUI-styled window. The inventory is Interface's; Tab opens it as well as the inventory key. Client only.

## [RVF Radial](RVFRadial)

Our own Lua mod (RVF Radial): a radial menu with the right-click actions, which often do not open with Viewpoint. Caps Lock (Mod Options) opens it on what Viewpoint outlines, on what is under the mouse otherwise, and on the vehicle menu in a car; it shows Viewpoint's own action list for that thing first and the whole game menu under "Everything here". Eight slices a ring with the likeliest straight up, down, left and right, number keys, an order that learns your picks, pin and hide, and a search box. Right click is unchanged unless turned on in Mod Options. Runs the game's own right-click actions. Client only.

## [RVF Held Items Fix](RVFHeldItemsFix)

Our own ZombieBuddy add-on: held items on Viewpoint Interface's inventory 3D character are drawn with the size and hold point the game gives them in the world, with held-bag models and gun parts. Two things differ from the world: a plain item in the hand (a book, a tin) is always shown, where the world shows it only while an action uses it, and the hands show what the character holds, not what an action puts into them for as long as it lasts. Only that 3D character changes. The jar and its source.
