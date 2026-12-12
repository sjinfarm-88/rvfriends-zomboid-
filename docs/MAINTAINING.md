# Updating what players get

Players pick up any change on `main` the next time they start through the shortcut, provided `version.txt` changed.

1. Change the files (usually `installer/playset-items.txt` and `installer/playset-mods.txt`, copied from the server ini's `WorkshopItems=` and `Mods=` lines; `RVFriendsAllInOne.ps1 -UpdateList` writes both from `Zomboid\Server\RVFriendsSPMP.ini`).
2. Put a line at the top of `CHANGES.txt` (players see the first 8 lines).
3. Bump `version.txt` (date plus a counter, e.g. `2026.12.12.2`).
4. Commit to `main`.

If `installer/RVFriendsFixes` changes, copy the whole folder from `Zomboid\mods\RVFriendsFixes`.

## Jar patches

`installer/patches/*.json` are made from the author's original jar and our fixed jar (one class changed). Ops: `[0, offset, length]` copies bytes of the player's original class, `[1, base64]` adds our bytes. The installer checks `jarSha1Original` before patching, and treats `jarSha1Bundled` (the older zip installers' fixed jar) or `classSha256Fixed` as already done. When an author updates the mod, the fix is skipped and the player is told; a new patch must then be made for the new version, if it still needs one.

## Safety

Every player's PC runs what is on `main`. Keep two-factor sign-in on the GitHub account, and don't add collaborators you wouldn't hand your PC to. Never commit IP addresses, passwords or personal paths.
