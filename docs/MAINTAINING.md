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
4. Commit to `main`. GitHub then runs `tools/check.ps1` on a Windows PC (Actions tab, "Check the app"): scripts must parse in Windows PowerShell 5.1, `version.txt` must match the top of `CHANGES.txt`, and the app must draw every screen. Pictures of every screen are attached to the run as "screens".

If `installer/RVFriendsFixes` changes, copy the whole folder from `Zomboid\mods\RVFriendsFixes`.

## The app (`gui/RVFriendsApp.ps1`)

One PowerShell file that shows a WPF window. The shortcuts start the copy in `%LOCALAPPDATA%\RVFriends`; when an update brings a newer app file, the app replaces that copy and restarts itself before running the setup. Keep the file plain ASCII.

- Preview a screen without changing anything: `powershell -File gui\RVFriendsApp.ps1 -Demo welcome` (also `update`, `working`, `ready`, `partial`, `problem`, `needgame`, `gameopen`, `offline`, `settings`, `guide`). Add `-Theme dark` or `-Theme contrast`.
- Save pictures of every screen: `-Shot C:\some\folder`.
- The app starts the installer with `-Gui -LogFile ...`; the installer then writes one `TAG|text` line per message (`STEP`, `OK`, `WARN`, `FAIL`, `PROGRESS`, `NEED`, `FACT`, `DONE`) and uses exit codes 0 done, 1 failed, 2 downloads not finished, 3 game folder not found, 4 game is running. Wording of `FAIL` and `WARN` lines is shown to players as-is, so keep them plain.
- If `RVFriends.bat` changes, rebuild `download/RVFriends-Updater.zip` (folder `RVFriends` with `RVFriends.bat` and `READ ME FIRST.txt`); the check fails when they differ.

## Jar patches

`installer/patches/*.json` are made from the author's original jar and our fixed jar (one class changed). Ops: `[0, offset, length]` copies bytes of the player's original class, `[1, base64]` adds our bytes. The installer checks `jarSha1Original` before patching, and treats `jarSha1Bundled` (the older zip installers' fixed jar) or `classSha256Fixed` as already done. When an author updates the mod, the fix is skipped and the player is told; a new patch must then be made for the new version, if it still needs one.

## Safety

Every player's PC runs what is on `main`. Keep two-factor sign-in on the GitHub account, and don't add collaborators you wouldn't hand your PC to. Never commit IP addresses, passwords or personal paths.
