# Updating what players get

Players pick up any change on `main` the next time they open the RV Friends app, provided `version.txt` changed. The app shows them "An update is ready" with the new entries from `CHANGES.txt`.

1. Change the files (usually `installer/playset-items.txt` and `installer/playset-mods.txt`, copied from the server ini's `WorkshopItems=` and `Mods=` lines; `RVFriendsAllInOne.ps1 -UpdateList` writes both from `Zomboid\Server\RVFriendsSPMP.ini`).
2. Put a new entry at the top of `CHANGES.txt`. Players read it under "What's new", so write it for them: plain words, what they will notice. The first line is the new version number, two spaces, and a short title; each point goes on its own line under it, starting with `  - `:

   ```
   2026.12.20.1  Two new vehicle mods and a fix
     - Added the W900 sleeper cab
     - Fixed doors that looked open when they were shut
   ```
3. Bump `version.txt` (date plus a counter, e.g. `2026.12.12.2`).
4. Commit to `main`. GitHub then runs `tools/check.ps1` on a Windows PC (Actions tab, "Check the app"); see "Tests" below. Pictures of every screen are attached to the run as "screens".

## Our own mods (`installer/RVFriendsFixes`, `installer/RVFriendsTBFreezeFix`)

They are not on the Workshop, so the setup copies them into each player's `Zomboid\mods`, and their ids are on the mod list. When one changes, copy its whole folder from `Zomboid\mods\<name>` (the empty `common` folder can't be stored here; the setup makes it).

- `RVFriendsTBFreezeFix` has a jar. ZombieBuddy approves a jar by its fingerprint and the setup pre-approves exactly the bundled one, so after rebuilding it put the new SHA-256 in `$OUR_JARS` in `tools/check.ps1`. The check fails for a jar it doesn't know: other authors' jars must never be stored here.
- A new mod of ours needs three things: its folder in `installer/`, a line in `$LOCAL_MODS` at the top of `installer/RVFriendsAllInOne.ps1`, and its id in `installer/playset-mods.txt` (it comes from the server ini). The check looks for all three.

## The app (`gui/RVFriendsApp.ps1`)

One PowerShell file that shows a WPF window. The shortcuts start the copy in `%LOCALAPPDATA%\RVFriends`; when an update brings a newer app file, the app replaces that copy and restarts itself before running the setup. The updater and that restart open the app through a shortcut of its own in that folder (`RV Friends Zomboid.lnk`), because Windows then shows the app's icon and name in the taskbar instead of PowerShell's. Keep the file plain ASCII.

- Preview a screen without changing anything: `powershell -File gui\RVFriendsApp.ps1 -Demo welcome` (also `checking`, `update`, `working`, `ready`, `partial`, `steam`, `problem`, `needgame`, `gameopen`, `offline`, `undone`, `settings`, `guide`; F6 steps through them). Add `-Theme dark` or `-Theme contrast`.
- Save pictures of every screen: `-Shot C:\some\folder`.
- The app starts the installer with `-Gui -LogFile ...`; the installer then writes one `TAG|text` line per message (`STEP`, `OK`, `INFO`, `WARN`, `FAIL`, `PROGRESS`, `NEED`, `FACT`, `DONE`) and uses exit codes 0 done, 1 failed, 2 not finished yet, 3 game folder not found, 4 game is running.
  - `FAIL` (the problem screen) and `WARN` (the "Good to know" / "What we know" box) are shown to players as-is, so keep them plain and say what to do. Don't name a button in a `WARN`: it can show on any screen. `INFO` and `OK` only go in the details.
  - `NEED` tells the app which screen fits: `game-folder`, `game-running`, `steam` (Steam can't be reached: "Steam isn't ready yet") and `redownload` (a file of the setup is missing: Try again downloads a fresh copy first).
- If `RVFriends.bat` changes, rebuild `download/RVFriends-Updater.zip` (folder `RVFriends` with `RVFriends.bat` and `READ ME FIRST.txt`); the check fails when they differ.

## Tests (`tools/check.ps1`)

Run without switches it checks the files (parse, ASCII, version, the zip, jars, our mods); that also works on your own PC. GitHub's Windows PC adds:

- `-Screens <folder>`: draws every screen in light, dark and contrast colours.
- `-Starts`: starts the app hidden (as the updater does) and from a minimised shortcut (as the desktop shortcut does) and checks that a normal window appears and that no console window is left on screen or in the taskbar.
- `-FirstStart`: does what a new player does. It unpacks `download/RVFriends-Updater.zip`, double-clicks `RVFriends.bat`, and checks that the updater and the app arrive from GitHub, the app opens by itself on its Welcome screen, the desktop and Start menu shortcuts are right, a second start closes itself, closing the window ends the app, the shortcut opens it again, an update that brings a newer app file is downloaded and the app replaces itself, restarts and carries on (the test presses Install by its name, the way a screen reader does), and `RVFriends-Undo.bat` opens the Undo question. It makes the real shortcuts (and removes them), so it refuses to run anywhere but on GitHub's test PC. `-StartShots <folder>` keeps pictures of the whole screen.
- `-Access`: opens every preview screen and asks Windows (UI Automation, the interface Narrator and other screen readers use) about each button, tick box, text box, progress bar and picture. Each must have a name to read out, and each one you can act on must be reachable with the keyboard. The log lists what would be read out on each screen. When you add a control, give it a name if its text isn't a plain string (`AutomationProperties.Name`).
- `-Helper`: builds a pretend Steam library and a pretend user folder in a temporary folder, then lets the app run the real setup helper: no game found, Steam not ready, a missing game file, a missing setup file, the whole setup twice, and undo. After each it checks the screen the app ended on and the files (our mods, the main-menu mod list, ZombieBuddy's approvals, the launch files, the backups). It refuses to run on a PC that has Steam, because it runs the real setup.

The folders these tests make have spaces and brackets in their names (`John Smith`, `Program Files (x86)`), because players' folders do.

The app's side of this is `-AutoTest <file>` with the variables `RVF_BASE` (the app's folder), `RVF_TEST_PLAN` (the runs: `bare`, `download`, `setup`, `undo`) and `RVF_TEST_GAME` (the game folder to use). `RVFriends.bat`, `RVFriends-Undo.bat` and `updater/Update.ps1` read two variables for the tests as well: `RVF_BASE`, and `RVF_BRANCH` (take the files from another branch or commit than `main`). Players never have these set. What no test here can do is talk to a real Steam, so downloads and the final "You're ready to play" are only ever tried on a real PC.

## Jar patches

True Ballistics no longer has one: its fix is the add-on above, and the setup only puts a jar that an earlier version changed back to the author's original (`Test-TbOurs` in the installer recognises ours).

`installer/patches/*.json` are made from the author's original jar and our fixed jar (one class changed). Ops: `[0, offset, length]` copies bytes of the player's original class, `[1, base64]` adds our bytes. The installer checks `jarSha1Original` before patching, and treats `jarSha1Bundled` (the older zip installers' fixed jar) or `classSha256Fixed` as already done. When an author updates the mod, the fix is skipped and the player is told; a new patch must then be made for the new version, if it still needs one.

## Safety

Every player's PC runs what is on `main`. Keep two-factor sign-in on the GitHub account, and don't add collaborators you wouldn't hand your PC to. Never commit IP addresses, passwords or personal paths.
