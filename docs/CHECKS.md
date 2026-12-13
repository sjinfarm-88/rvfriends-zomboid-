# Checks that run by themselves

## Comments kept to a minimum

GitHub runs `tools/few-comments.ps1` on every pull request and on `main` ("Comments kept to a minimum" in the Actions tab). Trevor's rule (2026-12-13): comments are welcome where they help, but they are kept to a minimum, and the code itself has to be clear enough for a developer to see what it does. Nothing in the code needs renaming for this.

The check fails for a file when either is true:

- More of its lines carry a comment than its allowance: 1 line for every 20 lines of the file that are not blank, and never fewer than 2.
- More than 2 lines in a row carry a comment.

Both numbers are at the top of the checker. It names each file and place that is over, and ends with how to fix it.

What it counts:

| Files | Counted as a comment |
| --- | --- |
| `.ps1`, `.psm1` | `#`, `<# #>`, and `<!-- -->` inside a here-string (the app's XAML) |
| `.bat`, `.cmd` | `rem`, `::` |
| `.lua` | `--`, `--[[ ]]` |
| `.java`, `.cs` | `//`, `/* */` |
| `.py` | `#`, and a string that stands alone as a statement (a docstring) |
| `.yml`, `.yaml` | `#` |
| `.txt` under `media/scripts/` | `/* */` |
| `.properties`, `.gitattributes` | a line that starts with `#` |

Text inside strings is never counted. PowerShell files are read with PowerShell's own parser; the other languages with one pattern each, at the top of the checker.

Not counted, because a program reads them:

- `#Requires` in PowerShell.
- The first line of `updater/Update.ps1` (`# RV Friends updater`) and of `gui/RVFriendsApp.ps1` (`# RV Friends app`), exactly those words. `RVFriends.bat` and the updater accept a download only when it starts with them, and old copies of `RVFriends.bat` on players' PCs will keep asking for them.

How to get a file back under its allowance:

- Delete a comment that repeats what the code next to it already shows.
- Keep one short line where a reader could not work out why from the code (a fact about the game, Windows or a past bug), and move the long version into `docs/MAINTAINING.md`.
- Delete a comment that tells whoever edits the file what to do. Instructions belong in `docs/MAINTAINING.md`, where Trevor can sign them off.
- Delete code that was switched off. Git keeps the old version.

Run it yourself with `pwsh tools/few-comments.ps1`; add `-ListEveryComment` to see each comment as `file:line`. `tools/few-comments-test.ps1` feeds the checker sample files in every language and files within and over the allowance, and fails when it misjudges one; add a sample there before changing a pattern or a number.

## Speed check (host PC only)

`tools/speed-check.ps1` compares every play session with the usual of the sessions before it, so that a change to the mod list that costs speed is noticed without anyone measuring. Nothing of it goes to players.

- It reads the game's own logs: `Zomboid\Logs\*_DebugLog*.txt` and the same files in `Zomboid\Logs\logs_*`. The numbers come from the line Let Me Drive writes every 10 seconds (`[LetMeDrive] on fps ...; ticks ...; engine work avg ...; OnTick top: ...`), the memory from Viewpoint's `process memory jumped` lines, the mod list from the game's `loading <mod>` lines.
- It writes `Speed-check.txt` (for people) and `sessions.json` (for programs) next to itself, or into `-OutDir`. A log it has seen and that has not grown is not read again.
- A session is one log. Its kind is `single player`, `hosted, your game` (the log lines carry a server time, `st:`) or `hosted, server side` (`DebugLog-server`). Kinds are never compared with each other.
- Left out: 10-second windows with fewer than 30 updates (menus, loading, pause) and the first 2 minutes in the world. A session needs 5 more minutes to be judged.
- Per session it keeps the middle value over its windows of: updates per second, work per update, mod script time per update (the 5 heaviest scripts of `OnTick`, `OnRenderTick` and `OnPlayerUpdate`, because Let Me Drive lists 5 on some PCs and 40 on others), the longest update of a window, and the most memory the game held.
- The usual is the middle value of up to 5 earlier judged sessions of the same kind. A number more than 15% worse is flagged and the session is `SLOWER`. The report then names the mods added or removed since the session before and the scripts that cost at least 0.15 ms per update more than usual.
- A play session is not a controlled test: the place, the zombies around and the age of the world move these numbers too. `SLOWER` means that somebody should look, not that a mod is guilty.

On the host PC a copy lives in `D:\Claude Work\speed-check`, and the test file `D:\Claude Work\rvfriends-tests\speed-check.json` has the app start it with the game (see "Tests that start with the game" in `MAINTAINING.md`). `tools/speed-check-test.ps1` builds sample logs and fails when the verdicts are wrong; GitHub runs it in Windows PowerShell 5.1 whenever the tool changes ("Speed check tool").
