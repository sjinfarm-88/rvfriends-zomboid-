# Checks that run by themselves

## No comments in our code

GitHub runs `tools/no-comments.ps1` on every pull request and on `main` ("No comments in our code" in the Actions tab). It fails when a file of ours contains a comment, lists each one as `file:line`, and ends with how to fix them. Trevor's rule (2026-12-13): the code has to explain itself, and an instruction in a comment is not one he signed off.

What it reads:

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

Two forms are allowed because a program reads them:

- `#Requires` in PowerShell.
- The first line of `updater/Update.ps1` (`# RV Friends updater`) and of `gui/RVFriendsApp.ps1` (`# RV Friends app`), exactly those words. `RVFriends.bat` and the updater accept a download only when it starts with them, and old copies of `RVFriends.bat` on players' PCs will keep asking for them.

How to fix a comment:

- It says what the code does: delete it and rename the variable, function or step so the name says it. A block that needed a heading becomes a function with that heading as its name.
- It says why (a fact about the game, Windows or a past bug): move the sentence into `docs/MAINTAINING.md` or the commit message.
- It tells whoever edits the file what to do: delete it. Instructions belong in `docs/MAINTAINING.md`.
- It is code that was switched off: delete it. Git keeps the old version.

Run it yourself with `pwsh tools/no-comments.ps1`. `tools/no-comments-test.ps1` feeds the checker sample files in every language and fails when it misjudges one; add a sample there before changing a pattern.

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
