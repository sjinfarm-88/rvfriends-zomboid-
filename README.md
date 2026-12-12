# RV Friends: Project Zomboid server setup

One-click setup and updater for the RV Friends Project Zomboid server (build 42.22.2, Project Viewpoint).

## For players

1. Download **[RVFriends-Updater.zip](https://github.com/sjinfarm-88/rvfriends-zomboid-/raw/main/download/RVFriends-Updater.zip)** and unzip it anywhere.
2. Close Project Zomboid, keep Steam open and logged in.
3. Double-click **RVFriends.bat**. If Windows says "Windows protected your PC", click *More info > Run anyway*.

The first run downloads every server mod through Steam (several GB), installs ZombieBuddy, applies our fixes and sets the shared settings. It leaves a **RV Friends Zomboid** shortcut on your desktop: start the game with it every time. It checks this page for changes, applies them, and then starts the game.

The full guide (joining the server, what gets changed, undo) is in [docs/READ ME FIRST.txt](docs/READ%20ME%20FIRST.txt).

## What's in here

| Path | What |
|---|---|
| `RVFriends.bat` | Launcher. Downloads the newest `updater/Update.ps1` and runs it. |
| `RVFriends-Undo.bat` | Puts back everything the setup changed. |
| `updater/Update.ps1` | Checks `version.txt`, downloads this repo when it changed, runs the installer, offers to start the game. |
| `installer/RVFriendsAllInOne.ps1` | The setup itself (Workshop downloads, ZombieBuddy, fixes, settings). Safe to run again; skips what's done. |
| `installer/playset-items.txt`, `playset-mods.txt` | The server's Workshop items and mod IDs. |
| `installer/RVFriendsFixes/` | Our own local fix mod (3D barricades for Viewpoint, right-click menu fix). |
| `installer/NRE_zz_RVFriends_NoPanelScan.lua` | Our add-on file for Nick's Rideable Elevators (switches off its panel scan under Viewpoint). |
| `installer/patches/*.json` | Fixes for two other authors' mods, stored as a change list only (see below). |
| `version.txt`, `CHANGES.txt` | Bump `version.txt` on every change, or players won't pick it up. |

## Other authors' mods

No file from another author's mod is stored here. Viewpoint - Interface and True Ballistics (Unofficial Update) don't grant permission to share modified copies, so each fix is a list of steps that changes one class inside the player's own Workshop copy. It is applied only when that copy is the exact version the fix was made for, checked by SHA-1 of the jar and SHA-256 of the class, and the original jar is kept next to it. All mods are downloaded by Steam from the Workshop.

Recoil & ADS is never patched (its licence forbids it).
