# RV Friends: Project Zomboid server setup

One-click setup and updater for the RV Friends Project Zomboid server (build 42.22.2, Project Viewpoint).

## For players

1. Download **[RVFriends-Updater.zip](https://github.com/sjinfarm-88/rvfriends-zomboid-/raw/main/download/RVFriends-Updater.zip)** and unzip it anywhere.
2. Close Project Zomboid, keep Steam open and logged in.
3. Double-click **RVFriends.bat**. If Windows says "Windows protected your PC", click *More info > Run anyway*. The RV Friends app opens.
4. Press **Install**, wait for "You're ready to play", then press **Play**.

The first install downloads every server mod through Steam (about 12 GB), installs ZombieBuddy, applies our fixes and sets the shared settings. The app leaves a **RV Friends Zomboid** shortcut on your desktop and in the Start menu: open it before you play. It tells you when there is an update, shows what changed, applies it and starts the game.

The full guide (joining the server, what gets changed, undo) is in [docs/READ ME FIRST.txt](docs/READ%20ME%20FIRST.txt).

## The app

A normal window, drawn by Windows' own PowerShell and WPF. There is no exe to install and nothing unsigned to run, so there is no new antivirus or SmartScreen prompt after the first double-click, and every line of it can be read here.

- First install: a "before you start" check (Steam, the game, free space), one Install button, and each step shown in plain words with a progress bar for the downloads. If Steam is closed or logged out it says so ("Steam isn't ready yet") and carries on from there when you press Keep going.
- Updates: "An update is ready" with what's new (from `CHANGES.txt`), then Update now. Optional Windows notification at start-up (Settings).
- Play button, a short guide for joining the server, Undo, and "Copy details for Trevor" when something goes wrong.
- On the PC that hosts the server: a Host a game button next to Play. On that PC both buttons start the game so that the server it hosts loads ZombieBuddy too, which the game's own Host button leaves out, and so that the server can't get stuck on "Downloaded X of Y" while it fetches mods (see [docs/MAINTAINING.md](docs/MAINTAINING.md)). On a player's PC, Play asks Steam to start the game.
- Also on the PC that hosts: tests that start with the game. Looking into a problem there sometimes needs a recording of a real play session (a log of Java's memory, a recorder for frame times). A test is one small file in a tests folder on that PC. The app lists the tests that are waiting, asks once before a new one runs, starts them with Play or Host a game and ends them when the game is quit, and it tries each one out first so that none can keep the game from starting. No player's PC has a tests folder, and nothing of this shows there (see [docs/MAINTAINING.md](docs/MAINTAINING.md)).
- Accessibility: every control works from the keyboard (Tab, Enter, Alt + underlined letter, F5 to check again, Ctrl + and Ctrl - for size), has a name for screen readers, and screen changes are announced. Follows Windows' dark mode, contrast themes and text size. Nothing is shown by colour alone.

## What's in here

| Path | What |
|---|---|
| `RVFriends.bat` | First start. Downloads the newest `updater/Update.ps1` and runs it. |
| `updater/Update.ps1` | Puts the newest app file in `%LOCALAPPDATA%\RVFriends` and opens it. |
| `gui/RVFriendsApp.ps1`, `gui/rvfriends.ico` | The app: checks `version.txt`, shows what's new, downloads this repo when it changed, runs the installer and shows its progress, starts the game. |
| `installer/RVFriendsAllInOne.ps1` | The setup itself (Workshop downloads, ZombieBuddy, fixes, settings). Safe to run again; skips what's done. `-Gui` makes it report to the app. |
| `installer/playset-items.txt`, `playset-mods.txt` | The server's Workshop items and mod IDs. |
| `installer/RVFDrivingView/` | Our own ZombieBuddy add-on for Viewpoint: easier to see while driving. A trailer that hides your vehicle from the third-person camera turns see-through, first person gets a seat height for each kind of vehicle, and a look-back key shows the view back along the vehicle's side. It changes no file of any other mod. The jar and its source. |
| `installer/RVFCompat/` | Our own ZombieBuddy add-on for game 42.23: points True Ballistics' and Recoil & ADS's calls at the game methods 42.23 changed, and keeps PatchBundle's animation file paths that 42.23 drops. Also lets three Viewpoint add-ons whose mod.info stops at 42.22 load on 42.23. Changes no file of any other mod. |
| `installer/RVFScriptFiles/` | Our own ZombieBuddy add-on: Legendary Naginata and NWMF Weaponry ship script files with the same names, and the game reads only one of each. It reads the other mod's copies too, so both keep their items, models and recipes. Changes no file of any other mod. |
| `installer/RVFFixes/` | Our own local fix mod (3D barricades for Viewpoint, right-click menu fix, multiplayer pump/revolver rack fix, Motorious cargo van size fix, other mods' map setup on a server with Let Me Drive, attachments for the Service Rifle, clearer iron sights on five Guns of Marz guns). |
| `installer/RVFCareers/` | Our own local mod with three careers: Semi Truck Driver (starts with a semi and a container trailer), Nomad (starts with an RV) and Professor (starts at a school). It needs the mod HydeCo Job Fair, which is on the list. |
| `tools/lua-tests/` | Tests for the Lua of those two mods that run without the game: `sh tools/lua-tests/run.sh` (needs `lua5.1`). |
| `installer/RVFUI/` | Our own Lua UI framework (RVF UI): a tabbed inventory on Tab, a Map notes tab listing every map note you made or were sent, and `RVFUI.registerTab` for other RVF mods to add tabs. In first and third person its tabs sit on Viewpoint - Interface's own screen through Interface's public `ViewpointUI.Hub.register`; in isometric view in its own NeatUI-styled window. Moves use the game's own timed actions (through Interface's `Inventory.Actions` when it is there). Client only. |
| `installer/RVFBody/` | Our own Lua mod for bodies: anatomy slots kept on the server, four elf lineages as character-creation traits (genetics levels, a path at level 5, a drawback each, Reverie), 6 machine implants and 3 grown grafts in tiers, installed and removed by surgery and limited by body capacity, and a Body tab plus an Implants and Genetics tab (in RVF UI when it runs, else from the right-click menu). Limbs stay with The Only Cure+; it reads them and changes none of its files. |
| `installer/RVFBodyModel/` | Our own player body (RVF Body Model, a ZombieBuddy jar mod; source in `42/src`): men and women in five builds (Slim, Average, Athletic, Heavy, ElfSlender) on the game's own skeleton and texture layout, for players only (zombies keep the game body). Clothes, hair and hats are reshaped to the build when they load, elf ears are worn items, and each player has a height. Reads each player's look from `RVFBody`; with RVF Body off everyone gets the Average body of their sex (sandbox option). |
| `installer/RVFRadial/` | Our own Lua mod (RVF Radial): a radial menu with the right-click actions, which often do not open with Viewpoint. Caps Lock (Mod Options) opens it on what Viewpoint outlines, on what is under the mouse otherwise, and on the vehicle menu in a car; it shows Viewpoint's own action list for that thing first and the whole game menu under "Everything here". Eight slices a ring with the likeliest straight up, down, left and right, number keys, an order that learns your picks, pin and hide, and a search box. Right click is unchanged unless turned on in Mod Options. Runs the game's own right-click actions. Client only. |
| `installer/RVFLogFixes/` | Our own mod (RVF Log Fixes) for errors the game logs with our list: the 82 Jeep J10 spare tires (84 Jeep XJ ships a same-named file that hides their template), the K30 dually roof spare, the Bronco Ranger spare tire and the 93 Mustang PD gun rack; empty KI5 vehicle hooks and leftover template names; Better Backpack Bottoms and MXMS Road Lib errors on a server; thirteen sandbox labels whose per cent signs the game could not format. Loads near the end of the list, after MXMS Road Lib |
| `installer/RVFPDA/` | Our own Lua mod for the Survivor PDA: 12 road missions whose reward (a supply cache or a parked vehicle) is marked on the map, mail dispatches for our three careers, trader stock and jobs for items of our other mods, and Convoy and Crew board pages (right-click the PDA). It adds entries to the PDA's own tables and changes none of its files. |
| `installer/RVFWiperMenu/` | Our own Lua mod: Viewpoint - Wipers & Wet Glass's wiper mode and washer on the vehicle menu (V), next to its wiper key. It sends the same messages the wiper key sends and changes no file of that mod. |
| `installer/RVFMarz/` | Our own Lua mod (RVF = RVFriends) that brings the guns Guns of Marz and Guns of Tien didn't make up to the Marz standard: the Service Rifle and two RPG Expanded guns also take the Marz magazines their clips are swapped for, guns with no Gunworks fire rate copy their Marz twin's, the Service Rifle, minigun and black powder guns spawn as kits through Marz's spawners, A-Life NPCs get Marz guns for A-Life's own, Recoil & ADS gets each Fallout and Gunsmithing gun's measured sights, 21 long guns take the Marz rail and its optics, one plain box in six in a Marz gun kit is a special load, Vorpally Sauced perk guns keep a special round's bonus, the Marz MAC-10 borrows the TEC-9's reload animation, Goldman's Fallout Firearms load Marz ammunition of their calibre, and every gun outside Marz and Tien gets Marz's "Information" tooltip section (formerly the RVFGunBalance and RVFGunTooltips mods). |
| `installer/RVFHeldItemsFix/` | Our own ZombieBuddy add-on: held items on Viewpoint Interface's inventory 3D character are drawn with the size and hold point the game gives them in the world, with held-bag models and gun parts. Two things differ from the world: a plain item in the hand (a book, a tin) is always shown, where the world shows it only while an action uses it, and the hands show what the character holds, not what an action puts into them for as long as it lasts. Only that 3D character changes. The jar and its source. |
| `installer/RVFRecoil/` | Our own ZombieBuddy add-on: recoil for the player's own shots in Viewpoint, from the hip and with Recoil & ADS's sights up, that stays steady however slowly the game runs. It keeps that mod's own "Recoil amount" at 0 and changes none of its files. The jar and its source. |
| `installer/RVFTBFreezeFix/` | Our own ZombieBuddy add-on: stops the True Ballistics aim freeze without changing any file of True Ballistics. The jar and its source. |
| `gui/RVFriendsHostAgent.jar`, `hostagent/` | Our own small Java add-on for the PC that hosts, and its source and test stand-ins. The game never reads the error output of the server it hosts, and a server that has written about 4 KB of it stops for good; the add-on reads it. On the host PC the app hands it to the game when it starts the game (Play or Host a game). |
| `installer/NRE_zz_RVFriends_NoPanelScan.lua` | Our add-on file for Nick's Rideable Elevators (switches off its panel scan under Viewpoint). |
| `installer/patches/*.json` | A fix for another author's mod (Viewpoint - Interface), stored as a change list only (see below). |
| `version.txt`, `CHANGES.txt` | Bump `version.txt` on every change, or players won't pick it up. `CHANGES.txt` is what players see under "What's new". |
| `tools/check.ps1`, `.github/workflows/check.yml` | Tests run on GitHub's PCs for every change (two with Windows, one with Linux for the Lua tests): every screen is drawn, the window is started the way the shortcut starts it, the whole setup and undo run against a pretend Steam library, the host add-on is run against a stand-in game and server, and Play and Host a game are pressed against a stand-in game and a stand-in Steam, with and without tests that start with the game. `tools/make_icon.py` draws the icon. |
| `RVFriends-Undo.bat` | Opens the app on its Undo question (also under Settings in the app). |

## Other authors' mods

No file from another author's mod is stored here, and `tools/check.ps1` fails if a jar that isn't ours turns up. All mods are downloaded by Steam from the Workshop.

- **Viewpoint - Interface** doesn't grant permission to share modified copies, so its fix is a list of steps that changes one class inside the player's own Workshop copy. It is applied only when that copy is the exact version the fix was made for, checked by SHA-1 of the jar and SHA-256 of the class, and the original jar is kept next to it.
- **True Ballistics (Unofficial Update)** is not changed at all. Its aim-freeze fix is our own add-on, `installer/RVFTBFreezeFix`, which ZombieBuddy applies in memory while the game runs. A True Ballistics jar that an earlier version of this setup changed is put back to the author's original from its backup.

Recoil & ADS is never patched (its licence forbids it). Its recoil shakes out of control when the game runs slowly, so our own add-on `installer/RVFRecoil` supplies the recoil instead, from the hip and with its sights up. Of that mod it uses two things only: the sight call it has for other mods, and its "Recoil amount" in Viewpoint's settings, which our add-on keeps at 0.
