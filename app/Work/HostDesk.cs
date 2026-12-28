using System.Collections;
using System.Web.Script.Serialization;

namespace RVFriends.Work;

enum Glyph { Info, Ok, Warn, Error }

sealed class DeskRow
{
    public string Place = "", Text = "", More = "";
    public Glyph Glyph;
    public bool NeedsALook => Glyph is Glyph.Warn or Glyph.Error;
}

sealed class DeskChecks
{
    public List<DeskRow> Rows = new();
    public List<string> Skipped = new();
    public string CopyText = "";
    public DateTime At;
}

sealed class LastGame
{
    public DateTime Started;
    public int Seconds, WorldAfterSeconds, WorldSeconds;
    public List<DeskRow> Rows = new();
    public string CopyText = "", LogsFolder = "", File = "";
}

sealed class HostTest
{
    public string Id = "", Sha = "", Title = "", What = "", From = "", State = "", Until = "", Details = "";
    public int SessionsToGo;
    public bool ChangesTheGame;
    public bool CanRun => State is "on" or "new" or "off" or "stopped";
}

// What the host desk knows, as the headless part of the PowerShell app writes it down.
sealed class HostDesk
{
    public bool HasDesk, HasTests, AsksFirst = true;
    public LastGame Last;
    public string DeskFolder = "";
    public List<HostTest> Tests = new();

    // Written by the helper a moment after the game has ended.
    public string NewestReport()
    {
        var games = Path.Combine(DeskFolder, "games");
        if (!HasDesk || !Directory.Exists(games)) return null;
        return Directory.GetDirectories(games).OrderByDescending(f => f, StringComparer.Ordinal).Select(f => Path.Combine(f, "report.json")).FirstOrDefault(File.Exists);
    }

    public static HostDesk Read(string json)
    {
        var top = Parse(json);
        return new HostDesk
        {
            HasDesk = IsTrue(top, "has_desk"),
            DeskFolder = Text(top, "desk_folder"),
            HasTests = IsTrue(top, "has_tests"),
            AsksFirst = IsTrue(top, "asks_first"),
            Last = top.TryGetValue("last_game", out var last) && last is Dictionary<string, object> game ? ReadGame(game) : null,
            Tests = Items(top, "tests").Select(ReadTest).ToList(),
        };
    }

    public static DeskChecks ReadChecks(string json)
    {
        var top = Parse(json);
        return new DeskChecks
        {
            Rows = Items(top, "rows").Select(ReadRow).ToList(),
            Skipped = Words(top, "skipped"),
            CopyText = Text(top, "copy_text"),
            At = Time(top, "at"),
        };
    }

    static LastGame ReadGame(Dictionary<string, object> game) => new()
    {
        Started = Time(game, "started"),
        Seconds = Number(game, "game_seconds"),
        WorldAfterSeconds = Number(game, "world_after_seconds"),
        WorldSeconds = Number(game, "world_seconds"),
        Rows = Items(game, "rows").Select(ReadRow).ToList(),
        CopyText = Text(game, "copy_text"),
        LogsFolder = Text(game, "kept_logs"),
        File = Text(game, "file"),
    };

    static HostTest ReadTest(Dictionary<string, object> test) => new()
    {
        Id = Text(test, "id"), Sha = Text(test, "sha256"), Title = Text(test, "title"), What = Text(test, "what"), From = Text(test, "from"),
        State = Text(test, "state"), Until = Text(test, "until"), Details = Text(test, "details"),
        SessionsToGo = Number(test, "sessions_to_go"), ChangesTheGame = IsTrue(test, "changes_the_game"),
    };

    static DeskRow ReadRow(Dictionary<string, object> row) => new()
    {
        Place = Text(row, "place"), Text = Text(row, "text"), More = Text(row, "more"),
        Glyph = Enum.TryParse<Glyph>(Text(row, "glyph"), true, out var glyph) ? glyph : Glyph.Info,
    };

    public static Dictionary<string, object> Parse(string json) => new JavaScriptSerializer { MaxJsonLength = int.MaxValue }.Deserialize<Dictionary<string, object>>(json);

    public static IEnumerable<Dictionary<string, object>> Items(Dictionary<string, object> from, string name) =>
        from.TryGetValue(name, out var list) && list is ArrayList items ? items.OfType<Dictionary<string, object>>() : Enumerable.Empty<Dictionary<string, object>>();

    public static List<string> Words(Dictionary<string, object> from, string name) =>
        from.TryGetValue(name, out var list) && list is ArrayList items ? items.OfType<string>().ToList() : new();

    public static string Text(Dictionary<string, object> from, string name) => from.TryGetValue(name, out var value) ? Convert.ToString(value, System.Globalization.CultureInfo.InvariantCulture) : "";
    public static bool IsTrue(Dictionary<string, object> from, string name) => from.TryGetValue(name, out var value) && value is true;
    public static int Number(Dictionary<string, object> from, string name) => from.TryGetValue(name, out var value) && value is int number ? number : 0;
    public static DateTime Time(Dictionary<string, object> from, string name) => DateTime.TryParse(Text(from, name), System.Globalization.CultureInfo.InvariantCulture, System.Globalization.DateTimeStyles.None, out var time) ? time : default;
}

sealed class HostStart
{
    public bool GetsReport;
    public string HelperTrouble = "", ReaderTrouble = "", Problem = "", WorldTrouble = "";
    public List<string> Running = new(), LeftOut = new();

    public static HostStart Read(string json)
    {
        var top = HostDesk.Parse(json);
        return new HostStart
        {
            GetsReport = HostDesk.IsTrue(top, "gets_report"),
            Problem = HostDesk.Text(top, "problem"),
            HelperTrouble = HostDesk.Text(top, "helper_trouble"),
            ReaderTrouble = HostDesk.Text(top, "reader_trouble"),
            Running = HostDesk.Words(top, "running"),
            LeftOut = HostDesk.Words(top, "left_out"),
        };
    }
}
