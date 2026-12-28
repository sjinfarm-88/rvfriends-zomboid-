# RV Friends: Project Zomboid server setup

One-click setup and updater for the RV Friends Project Zomboid server (build 42.23, Project Viewpoint).

New here? Start with [For players](#for-players). Looking for a mod? See [Our mods](#our-mods).

## For players

1. Download **[RVFriends-Updater.zip](https://github.com/sjinfarm-88/rvfriends-zomboid-/raw/main/download/RVFriends-Updater.zip)** and unzip it anywhere.
2. Close Project Zomboid, keep Steam open and logged in.
3. Double-click **RVFriends.bat**. If Windows says "Windows protected your PC", click *More info > Run anyway*. The RV Friends app opens.
4. Press **Install**, wait for "You're ready to play", then press **Play**.

The first install downloads every server mod through Steam (about 12 GB), installs ZombieBuddy, applies our fixes and sets the shared settings. The app leaves a **RV Friends Zomboid** shortcut on your desktop and in the Start menu: open it before you play. It tells you when there is an update, shows what changed, applies it and starts the game.

The full guide (joining the server, what gets changed, undo) is in [docs/READ ME FIRST.txt](docs/READ%20ME%20FIRST.txt).

## Our mods

<!-- our mods: written by tools/front_page.py -->

19 mods of our own, all named RVF, in 6 sections. The setup installs every one of them. A section's page describes its mods in full.

### [Body and characters](mods/Body)

Who your character is: heritage, implants, armour and the character creator.

| Mod | Version | What it does |
|---|---|---|
| [RVF Body](mods/Body/RVFBody) | 1.11.2 | Elf and half-elf heritage, implants and surgery, elven arms and armour |
| [RVF Creator](mods/Body/RVFCreator) | 2.6.2 | Heritage and starting implants on the character creation screen |

### [Careers and missions](mods/Careers)

Ways to start and things to do.

| Mod | Version | What it does |
|---|---|---|
| [RVF Careers](mods/Careers/RVFCareers) | 1.0.0 | Three careers: Semi Truck Driver, Nomad and Professor |
| [RVF PDA](mods/Careers/RVFPDA) | 1.0.3 | Road missions, career dispatches and trader stock for the Survivor PDA |

### [Interface](mods/Interface)

What you see on the screen and how you reach it.

| Mod | Version | What it does |
|---|---|---|
| [RVF UI](mods/Interface/RVFUI) | 1.20.2 | Skills, Health and Map notes tabs, minimap, compass, moodles and other HUD pieces |
| [RVF Radial](mods/Interface/RVFRadial) | 2.0.0 | A radial menu on Caps Lock with every right-click action |
| [RVF Held Items Fix](mods/Interface/RVFHeldItemsFix) | 1.0.1 | Held items drawn at the right size on the inventory's 3D character |

### [Vehicles](mods/Vehicles)

Driving in Viewpoint, and what vehicles need.

| Mod | Version | What it does |
|---|---|---|
| [RVF Driving View](mods/Vehicles/RVFDrivingView) | 1.1.0 | See-through trailers, seat height and a look-back key |
| [RVF Roadworthy](mods/Vehicles/RVFRoadworthy) | 0.3.0 | Real air brakes, trailers that brake, service at real-life distances and dates, engine swaps, and a real dash for each vehicle |
| [RVF Wiper Menu](mods/Vehicles/RVFWiperMenu) | 1.0.1 | Windshield wipers and washer on the vehicle menu (V) |
| [RVF Seat Belts](mods/Vehicles/RVFSeatBelts) | 1.0.0 | Seat belts for every vehicle: buckle up and a crash hurts half as much |

### [Weapons](mods/Weapons)

Guns, recoil and aiming.

| Mod | Version | What it does |
|---|---|---|
| [RVF Marz](mods/Weapons/RVFMarz) | 1.6.2 | Brings every other mod's guns up to the Guns of Marz standard |
| [RVF Steady Recoil](mods/Weapons/RVFRecoil) | 1.2.2 | Recoil that stays steady when the game runs slowly |
| [RVF True Ballistics Freeze Fix](mods/Weapons/RVFTBFreezeFix) | 1.0.1 | Stops the freeze True Ballistics can hit while aiming |

### [Fixes](mods/Fixes)

Repairs for the game and for other authors' mods, without changing their files.

| Mod | Version | What it does |
|---|---|---|
| [RVF Fixes](mods/Fixes/RVFFixes) | 1.10.1 | Barricades and metal furniture in 3D, menu, vehicle, gun, item and recipe fixes |
| [RVF Log Fixes](mods/Fixes/RVFLogFixes) | 1.3.2 | Fixes for errors the game logs with our mod list |
| [RVF 42.23 Compat](mods/Fixes/RVFCompat) | 1.4.2 | Keeps mods made for game 42.22 working on 42.23 |
| [RVF Roof Eaves](mods/Fixes/RVFRoofEaves) | 1.1.1 | Closes the gaps under the west and north edges of roofs in Viewpoint |
| [RVF Script Files](mods/Fixes/RVFScriptFiles) | 1.1.0 | Lets mods whose script files share a name both keep their items |

<!-- end of our mods -->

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
| `tools/lua-tests/` | Tests for the Lua of our mods that run without the game: `sh tools/lua-tests/run.sh` (needs `lua5.1`). |
| `tools/java/` | `build-jars.sh` rebuilds our jars from their sources and compares them byte for byte; `built-from.txt` records which sources each jar came from, which `check-record.sh` checks on GitHub with the recoil model test. |
| `tools/hook-rules.json` | What our fixes hook in other mods. The host desk and the mod review on the host PC check it after mods update. |
| `gui/RVFriendsHostAgent.jar`, `hostagent/` | Our own small Java add-on for the PC that hosts, and its source and test stand-ins. The game never reads the error output of the server it hosts, and a server that has written about 4 KB of it stops for good; the add-on reads it. On the host PC the app hands it to the game when it starts the game (Play or Host a game). |
| `mods/` | Our own mods, one folder each, in sections: see [Our mods](#our-mods). `mods/mods.json` is the same list for programs to read; `tools/front_page.py` keeps both in step with each `mod.info`. |
| `installer/patches/*.json` | A fix for another author's mod (Viewpoint - Interface), stored as a change list only (see below). |
| `version.txt`, `CHANGES.txt` | Bump `version.txt` on every change, or players won't pick it up. `CHANGES.txt` is what players see under "What's new". |
| `tools/check.ps1`, `.github/workflows/check.yml` | Tests run on GitHub's PCs for every change (two with Windows, one with Linux for the Lua tests): every screen is drawn, the window is started the way the shortcut starts it, the whole setup and undo run against a pretend Steam library, the host add-on is run against a stand-in game and server, and Play and Host a game are pressed against a stand-in game and a stand-in Steam, with and without tests that start with the game. `tools/make_icon.py` draws the icon. |
| `RVFriends-Undo.bat` | Opens the app on its Undo question (also under Settings in the app). |

## Other authors' mods

No file from another author's mod is stored here, and `tools/check.ps1` fails if a jar that isn't ours turns up. All mods are downloaded by Steam from the Workshop.

- **Viewpoint - Interface** doesn't grant permission to share modified copies, so its fix is a list of steps that changes one class inside the player's own Workshop copy. It is applied only when that copy is the exact version the fix was made for, checked by SHA-1 of the jar and SHA-256 of the class, and the original jar is kept next to it.
- **True Ballistics (Unofficial Update)** is not changed at all. Its aim-freeze fix is our own add-on, `mods/Weapons/RVFTBFreezeFix`, which ZombieBuddy applies in memory while the game runs. A True Ballistics jar that an earlier version of this setup changed is put back to the author's original from its backup.

Recoil & ADS's files are never changed or shipped (its licence forbids it). On 42.23, RVF Compat points its two `GameClient.getPlayers` calls at the 42.23 method in memory while its author is asked for permission or a 42.23 build. Its recoil shakes out of control when the game runs slowly, so our own add-on `mods/Weapons/RVFRecoil` supplies the recoil instead, from the hip and with its sights up. Of that mod it uses only the sight calls it offers other mods and its "Recoil amount" in Viewpoint's settings, which our add-on keeps at 0.
