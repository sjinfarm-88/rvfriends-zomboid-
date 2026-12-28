namespace RVFriends;

// Made-up answers of the host desk for the preview screens, in the form the real ones come in.
static class DemoHost
{
    const string FineRows = @"
{""place"":""game"",""glyph"":""ok"",""text"":""Game 42.23.0"",""more"":""Unchanged since your last start (Tue 22 Dec, 6:55 PM).""},
{""place"":""steam"",""glyph"":""ok"",""text"":""Steam has nothing waiting to download"",""more"":""For the mods on your server list.""},
{""place"":""steam"",""glyph"":""ok"",""text"":""All 486 Workshop items on your list are on disk"",""more"":""""},
{""place"":""mods"",""glyph"":""info"",""text"":""The game skips 1 mod on your list"",""more"":""ViewpointVisualFixes: it says it stops at 42.22. The same as at your last game.""},
{""place"":""ours"",""glyph"":""ok"",""text"":""Our own 21 mods match the download"",""more"":""""},
{""place"":""ours"",""glyph"":""ok"",""text"":""Our fixes' hooks still fit"",""more"":""None of the mods they lean on changed since the review.""}";

    public const string FineChecks = @"{""rows"":[" + FineRows + @",{""place"":""mods"",""glyph"":""ok"",""text"":""The mod review is up to date"",""more"":""Last run Tue 22 Dec, 2:10 PM; nothing on your list changed since.""}],""skipped"":[""ViewpointVisualFixes""],""copy_text"":""preview""}";

    public const string Checks = @"{""rows"":[" + FineRows + @",
{""place"":""mods"",""glyph"":""warn"",""text"":""The mod review is due"",""more"":""It last ran Mon 21 Dec, 6:25 PM. 12 mods on your list changed since then, 3 of them with Java files.""}],
""skipped"":[""ViewpointVisualFixes""],""copy_text"":""preview""}";

    public const string News = @"{""game"":1,""started"":"""",""mods"":[{""title"":""Clip Space"",""at"":""2026-12-28T15:58:27""},{""title"":""Guns of Marz"",""at"":""2026-12-28T16:21:10""}]}";
    public const string Guests = @"[28-12-26 20:12:01.000] 76561190000000001 ""Robin"" attempting to join.
[28-12-26 20:12:01.100] 76561190000000001 ""Robin"" allowed to join.
[28-12-26 20:14:10.000] 76561190000000001 ""Robin"" attempting to join used queue.
[28-12-26 20:15:41.000] 76561190000000001 ""Robin"" fully connected (1,1,0).
[28-12-26 20:24:03.000] 76561190000000003 ""Sam"" attempting to join.
[28-12-26 20:24:03.100] 76561190000000003 ""Sam"" allowed to join.
[28-12-26 20:24:09.000] Connection disconnect index=2 guid=3 id=76561190000000003.
[28-12-26 20:27:20.000] 76561190000000003 ""Sam"" attempting to join.
[28-12-26 20:27:20.100] 76561190000000003 ""Sam"" allowed to join.
[28-12-26 20:27:25.000] Connection disconnect index=2 guid=3 id=76561190000000003.
[28-12-26 20:29:50.000] 76561190000000002 ""Alex"" attempting to join.
[28-12-26 20:29:50.100] 76561190000000002 ""Alex"" allowed to join.
[28-12-26 20:31:02.000] 76561190000000003 ""Sam"" attempting to join.
[28-12-26 20:31:02.100] 76561190000000003 ""Sam"" allowed to join.
[28-12-26 20:31:08.000] Connection disconnect index=2 guid=3 id=76561190000000003.
";
    public static readonly DateTime LastSave = new(2026, 12, 28, 16, 15, 0);

    public const string Desk = @"{""has_desk"":true,""has_tests"":true,""asks_first"":true,
""last_game"":{""started"":""2026-12-22T19:04:11"",""game_seconds"":8220,""world_after_seconds"":398,""world_seconds"":7790,""kept_logs"":"""",""copy_text"":""preview"",""rows"":[
{""glyph"":""ok"",""text"":""It ended cleanly"",""more"":""The game's log ends with its own goodbye line.""},
{""glyph"":""ok"",""text"":""Your server saved before it stopped"",""more"":""It stopped when your game left it, as a hosted server does.""},
{""glyph"":""info"",""text"":""Errors logged: 5 by your game, 78 by your server"",""more"":""Most in your game: AngelCodeFont.parseFnt (3).""},
{""glyph"":""ok"",""text"":""All 9 of our add-ons said they were working"",""more"":""""},
{""glyph"":""warn"",""text"":""The server's mod scripts ran slower than usual"",""more"":""hosted, your game: as usual; hosted, server side: slower than usual""}]},
""tests"":[
{""id"":""java-memory-log"",""title"":""Java memory log"",""what"":""Writes down when Java tidies its memory in the game and in the server you host. Only records."",""from"":""Java memory and garbage collection"",""state"":""on"",""until"":""2026-12-31"",""sessions_to_go"":1},
{""id"":""fps-recording"",""title"":""Fps recording"",""what"":""Saves the game's fps numbers every 10 seconds from one minute after you are in the world. Drive, visit a town and open the map twice."",""from"":""Raise fps without losing graphics quality"",""state"":""new"",""until"":""2026-12-27"",""sessions_to_go"":1},
{""id"":""newer-memory-cleaner"",""title"":""Newer memory cleaner"",""what"":""Runs the game with a newer way of tidying Java's memory, to see whether the short freezes get rarer."",""from"":""Java memory and garbage collection"",""state"":""new"",""until"":""2026-12-31"",""sessions_to_go"":1,""changes_the_game"":true},
{""id"":""server-log"",""title"":""Server network log"",""what"":""Counts what your server sends to each friend while you host."",""from"":""Hosted server and network"",""state"":""off"",""until"":""2026-12-29"",""sessions_to_go"":0}]}";

    static Work.WorldCopy Copy(int day, int hour, int minute, int megabytes, string why, bool staysForever = false) => new() { SavedAt = new DateTime(2026, 12, day, hour, minute, 0), Bytes = (long)megabytes << 20, Why = why, StaysForever = staysForever };
    static Work.Trip Trip(int day, int hour, int minute, int minutes) => new() { Started = new DateTime(2026, 12, day, hour, minute, 0).AddMinutes(-minutes - 9), Ended = new DateTime(2026, 12, day, hour, minute, 0), WorldSeconds = minutes * 60 };

    public static readonly Work.WorldView World = new()
    {
        SavedAt = new DateTime(2026, 12, 28, 16, 15, 0),
        Copies = { Copy(28, 16, 15, 31, "After your game"), Copy(27, 23, 20, 31, "Before update 2026.12.28.1"), Copy(26, 21, 2, 31, "Before going back", true), Copy(18, 17, 17, 30, "After your game"), Copy(15, 21, 40, 30, "Before update 2026.12.15.2"), Copy(13, 22, 44, 29, "Copied by the game") },
        Trips = { Trip(13, 22, 44, 80), Trip(18, 17, 17, 175), Trip(26, 21, 2, 96), Trip(27, 23, 20, 210), Trip(28, 16, 15, 185) },
    };
}
