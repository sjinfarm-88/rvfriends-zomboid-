# Checks that run by themselves

## Comments: no new ones, the old ones kept to a minimum

GitHub runs `tools/few-comments.ps1` on every pull request and on `main` ("Comments kept to a minimum" in the Actions tab). The rule since 2026-12-26: our code carries no comments, and code that needs one gets clearer names or smaller functions instead.

On a pull request, a comment that is not on the base branch yet fails the check. Moving a commented line or its whole file is fine; rewording a comment counts as adding one. Four kinds may still be added:

- A licence or copyright notice: `Copyright 2026 ...`, `Licensed under ...`, `SPDX-License-Identifier: ...`. The word alone is not enough.
- The description of something public that others call: `/** */` or `///` above `public`, `---` above a Lua function that is not local.
- A comment of at most 2 lines with a link that explains a limit from outside.
- A fact forced by something we cannot change, written as `Forced by <the game, Viewpoint, Windows, a mod>: <the fact>`, at most 2 lines. Not forced by ourselves.

The comments from before that rule are cleared mod by mod. Until then every file also stays within the older limits.

The check fails for a file when either is true:

- More of its lines carry a comment than its allowance: 1 line for every 20 lines of its code, and never fewer than 2. A line of code is a line that still has something on it once the comments are taken away, so deleting comments never makes the allowance smaller.
- More than 2 lines in a row carry a comment.

These numbers are from 2026-12-13. They are at the top of the checker. It names each file and place that is over, and ends with how to fix it.

What it counts:

| Files | Counted as a comment |
| --- | --- |
| `.ps1`, `.psm1` | `#`, `<# #>`, and `<!-- -->` inside a here-string (the app's XAML) |
| `.bat`, `.cmd` | a line that starts with `rem` or `::` |
| `.lua` | `--`, `--[[ ]]` |
| `.java`, `.cs` | `//`, `/* */` |
| `.py` | `#`, and a string that stands alone as a statement (a docstring) |
| `.yml`, `.yaml` | `#` |
| `.txt` under `media/scripts/` | `/* */` |
| `.properties` | a line that starts with `#` or `!` |
| `.sh` | `#` at the start of a word, not inside quotes or a here-document |
| `.xml`, `.xaml`, `.csproj`, `.targets` | `<!-- -->` |
| `.gitattributes` | a line that starts with `#` |

PowerShell files are read with PowerShell's own parser, so nothing inside a PowerShell string is taken for a PowerShell comment. The other languages are read with one pattern each, at the top of the checker; a pattern knows the language's strings and comments, not its whole grammar.

What it does not see:

- Inside a PowerShell here-string only XAML's `<!-- -->` is looked for. C# handed to `Add-Type` in a here-string is not read, so `//` there is not counted.
- A note written as a string (`$null = 'remember to ...'`) is a string to the checker. A reviewer has to catch that.
- In `.bat` files a `rem` behind `&` on a line of code. In `.yml` files the text of a `run: |` block is read as YAML, so a `#` after a space in it is counted.
- A Python docstring on the same line as its `def`.
- Text behind a copyright line in the same block comment. A licence text written line by line with `#` or `--` is stopped from its second line on: write it as one block, or keep it in a file of its own.
- In `.sh` files quotes inside `$( )` inside quotes can make a `#` look like a comment.
- Any other kind of file, among them `mod.info`, `sandbox-options.txt`, `.json` and the play files of RVF Playtest. A comment that moves from such a file into one that is read counts as new.

Not counted, because a program reads them:

- A first line that starts with `#!/`.
- `#Requires` at the start of a line in PowerShell.
- The first line of `updater/Update.ps1` and of `gui/RVFriendsApp.ps1`, when it begins with `# RV Friends updater` and `# RV Friends app`. `RVFriends.bat` and the updater accept a download only when it starts with those words, and old copies of `RVFriends.bat` on players' PCs will keep asking for them. The check fails when one of the two files no longer starts that way.

How to get a file back under its allowance:

- Delete a comment that repeats what the code next to it already shows.
- Move what a reader could not work out from the code into `docs/MAINTAINING.md`, unless it is one of the four kinds above.
- Delete a comment that tells whoever edits the file what to do. Instructions belong in `docs/MAINTAINING.md`, where Trevor can sign them off.
- Delete code that was switched off. Git keeps the old version.

Run it yourself with `pwsh tools/few-comments.ps1` (PowerShell 7; it is not run in Windows PowerShell 5.1 anywhere); add `-ListEveryComment` to see each comment as `file:line`. `-NewSince origin/main` looks only for new comments, in the commits of your branch. In a clone it checks the files git tracks. `tools/few-comments-test.ps1` feeds the checker sample files in every language, with Linux and with Windows line ends and through git's file list, files within and over the allowance, and a small git history with added, moved and reworded comments. It fails when the checker misjudges one; add a sample there before changing a pattern or a number.

## Speed check (host PC only)

`tools/speed-check.ps1` compares every play session with the usual of the sessions before it, so that a change to the mod list that costs speed is noticed without anyone measuring. Nothing of it goes to players.

Where the numbers come from:

- The game's own logs: `Zomboid\Logs\*_DebugLog*.txt` and the same files in `Zomboid\Logs\logs_*`. One log is one session.
- The line Let Me Drive writes every 10 seconds while its debug option is on (`[LetMeDrive] on fps ...; ticks ...; engine work avg ...; OnTick top: ...`, with `OFF` in place of `on` when its smoothing is switched off). `ticks` counts the game's updates since the line before.
- Memory from Viewpoint's `process memory jumped` lines, the mod list from the game's `loading <mod>` lines.

What a session is made of:

- Its kind is `single player`, `hosted, your game` (the log lines carry a server time, `st:`) or `hosted, server side` (`DebugLog-server`). Kinds are never compared with each other.
- Updates per second are the updates of a 10-second line divided by the seconds on the clock since the line before. Let Me Drive does not count an update that took 5 seconds or longer (it cannot tell such a freeze from a loading screen) and writes a `FREEZE` line for it, so those seconds are taken out of the time played. They are reported as halts.
- Left out: lines with fewer than 30 updates (menus, loading, pause), lines with less than 5 seconds of play left, and the first 2 minutes in the world. A session needs 5 more minutes to be judged.
- Per session the tool keeps the middle value over its lines of: updates per second, work per update, mod script time per update (the 5 heaviest scripts of `OnTick`, `OnRenderTick` and `OnPlayerUpdate`, because Let Me Drive lists 5 on some PCs and 40 on others), the longest update of a line, and the most memory the game held.

The verdict:

- The usual is the middle value of up to 5 earlier judged sessions of the same kind. There is no verdict before 3 of them exist (`no usual yet`).
- A number is flagged when it is more than 15% worse than the usual and also worse than in every one of those earlier sessions. A session with a flagged number is `SLOWER`. Sessions of the same mod list differ by more than 15% on their own, which is why the second condition is there.
- The report names the mods added or removed since the session before and the scripts that cost at least 0.15 ms per update more than usual.
- A play session is not a controlled test: the place, the zombies around and the age of the world move these numbers too. `SLOWER` means that somebody should look, not that a mod is guilty. The tool always ends with exit code 0; the verdict is in its two files.

Limits to know:

- The game empties its log each time the log passes about 10 MB (`ZLogger.checkSizeUnsafe`, game 42.22.2). With Let Me Drive's lines in it that happens within a long session. The tool reads what is left: the last part of the session, without the `loading <mod>` lines. It notices this by a first line that is more than 3 minutes later than the time in the log's name, marks the session with `*` and says how many minutes are missing.
- The server's log listed no mods in any of the three hosted sessions read so far, so a server-side session shows the number of mods only.
- A session without Let Me Drive's lines (the mod off the list, or its debug option off) is not seen. When a log holds such lines in a shape the tool cannot read, the report starts with a warning.

What it keeps:

- `Speed-check.txt` (for people) and `sessions.json` (for programs) next to itself, or in `-OutDir`. A clone's `.gitignore` keeps both out of git.
- `sessions.json` holds the newest 100 sessions, each with its mod ids as one line of text separated by `;`, and the name and size of every other log it has read. A log whose size has not changed is not opened again. A log that another program holds, or that the game is moving, is left for the next run.
- The file is written under another name first and then moved into place. One that cannot be read is set aside as `sessions.json.damaged` and built again from the logs. So is one written by an older version of the tool.

On the host PC a copy of the tool lives in `D:\Claude Work\speed-check`, and the test file `D:\Claude Work\rvfriends-tests\speed-check.json` has the app start it with the game and again when the game has closed (see "Tests that start with the game" in `MAINTAINING.md`). That copy is put there by hand, so it has to be replaced when the tool changes, and the test file runs out on 2027-01-12. `tools/speed-check-test.ps1` builds sample logs and fails when the numbers or verdicts are wrong; GitHub runs it in Windows PowerShell 5.1 whenever the tool changes ("Speed check tool").

## Messages between a game and its server that get lost

`tools/lua_messages.py mods` reads the Lua of each mod and stops two mistakes. `tools/test_lua_messages.py` is its test.

- **Sent too early.** `sendClientCommand` in a function that one of these events runs: `OnNewGame`, `OnInitWorld`, `OnPreMapLoad`, `OnGameStart`, `OnCreatePlayer`, `OnLoad`. Also when a function in between calls it. In 42.23 the game hands a message on only when `GameClient.ingame` is set, and the first update of the running game sets it, after all of them. What stands in `if not isClient() then` only runs without a server and is left alone. The message is dropped without a word. Send it from the first `OnTick`, or ask on `OnTick` until the server answers.
- **Arrives as nil.** A message whose every value is a field (`record(p).seat`) or the result of a call. When all are nil the table is empty, and the game sends an empty table as nothing, so `args.seat` in the reader is an error. Look first (`if not args then return end`, `args = args or {}`), or send a value that is always there. A plain variable counts as always there, and so do numbers from `math` and `ZombRand` and answers of `isX`, `hasX` and `canX`.

It does not see: a function kept under another name (`local send = sendClientCommand`), one reached through a list (`handlers[name]()`), a message put together before it is sent (`local m = {} ... send(m)`), or a plain variable that is nil.

`tools/lua_messages_known.txt` holds the exceptions: `early` or `empty`, the file's name, and the reason. In it are mistakes a thread is mending, which go out with the mend, and sound Lua the check stops wrongly. For the second kind mend the check first if that is possible.

## Java patches that are left out without a word

ZombieBuddy says nothing when a patch finds no place in the game's class. Two checks in `tools/java/check-record.sh`:

- `zb_access_check.py` stops a patch that takes an array as `@Patch.Argument`. ZombieBuddy 2.3.4 never puts such a patch in: declare the parameter `Object` and cast it in a public method of ours.
- `patches_in.py check .` stops a jar with patches that has no line for exactly this jar in `tools/patches-in.txt`. A line is written only after ZombieBuddy itself put every patch into the game's classes and Java verified them. That needs the game's jar, which cannot be stored here, so whoever builds a jar runs `patches_in.py write . <jar>` and commits the line with the jar. How: `tools/java/README.md`.
