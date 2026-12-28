using Microsoft.Win32;

namespace RVFriends.Work;

enum JoinStage { Asking, AtTheMods, LoadingMods, LoadingWorld, InTheWorld }

sealed class JoinTry
{
    const int ModsTakeSeconds = 30;

    public DateTime At;
    public DateTime? Ended;
    public JoinStage Stage;
    public string Refusal = "";

    public bool Failed => Refusal != "" || Ended != null && Stage != JoinStage.InTheWorld;
    public bool IsOnTheWay => Ended == null && Refusal == "" && Stage != JoinStage.InTheWorld;

    public void End(DateTime at)
    {
        Ended ??= at;
        if (Stage == JoinStage.AtTheMods && (Ended.Value - At).TotalSeconds > ModsTakeSeconds) Stage = JoinStage.LoadingMods;
    }
}

sealed class Guest
{
    public string SteamId = "", Name = "";
    public List<JoinTry> Tries = new();

    public JoinTry Last => Tries.Last();
    public int FailedInARow => Tries.AsEnumerable().Reverse().TakeWhile(t => t.Failed).Count();
}

sealed class MissingInvite
{
    public string Name = "";
    public DateTime PlayedAt;
}

static class Guests
{
    const int DaysAnEarlierGameCounts = 60;
    const long FirstSteamId = 76561197960265728;
    const string AnySteamId = @"7656119\d{10}";

    static readonly Regex Line = new(@"^\[(?<at>\d\d-\d\d-\d\d \d\d:\d\d:\d\d)[^\]]*\] (?<said>.*?)\.?\r?$", RegexOptions.Multiline | RegexOptions.Compiled);
    static readonly Regex Step = new(@"^(?<id>" + AnySteamId + @")(?:\(owner=\d+\))? ""(?<name>.*)"" (?<step>attempting to join used queue|attempting to join|allowed to join|fully connected)", RegexOptions.Compiled);
    static readonly Regex Refused = new(@"^access denied: user ""(?<name>.*?)"" (?<why>.*)$", RegexOptions.Compiled);
    static readonly Regex Gone = new(@"^Connection (?:disconnect|remove) .*\bid=(?<id>" + AnySteamId + ")", RegexOptions.Compiled);

    static readonly (string Part, string Words)[] Refusals =
    {
        ("already connected", "Their last visit isn't over yet. It works again after a minute."),
        ("too busy", "The server was too busy."),
        ("is banned", "They are banned on this server."),
        ("ping is too high", "Their connection was too slow."),
        ("Steam session", "Steam didn't confirm who they are. Starting Steam again helps."),
        ("InvalidUsernamePassword", "The password isn't the one of that user name."),
        ("UserPasswordRequired", "The password was left empty."),
        ("UnknownUsername", "The server doesn't know that user name."),
        ("DuplicateAccount", "That user name belongs to someone else."),
        ("MaxAccountsReached", "They have too many user names on this server already."),
    };

    public static string HostId => Convert.ToInt64(Registry.GetValue(@"HKEY_CURRENT_USER\Software\Valve\Steam\ActiveProcess", "ActiveUser", 0) ?? 0) is > 0 and var account ? $"{FirstSteamId + (uint)account}" : "";

    static string Logs => Path.Combine(Places.Zomboid, "Logs");

    public static List<Guest> Now(HostedServer server)
    {
        if (server == null || !Directory.Exists(Logs)) return new();
        var log = Directory.GetFiles(Logs, "*_user.txt").Where(f => File.GetLastWriteTime(f) >= server.Started).OrderByDescending(File.GetLastWriteTimeUtc).FirstOrDefault();
        return log == null ? new() : Read(ReadLog(log), HostId);
    }

    static string ReadLog(string path)
    {
        try { return Files.ReadShared(path, 16 << 20); }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return ""; }
    }

    public static List<Guest> Read(string log, string hostId)
    {
        var guests = new List<Guest>();
        foreach (Match line in Line.Matches(log))
        {
            if (!DateTime.TryParseExact(line.Groups["at"].Value, "dd-MM-yy HH:mm:ss", System.Globalization.CultureInfo.InvariantCulture, System.Globalization.DateTimeStyles.None, out var at)) continue;
            var said = line.Groups["said"].Value;
            if (Step.Match(said) is { Success: true } step) Take(guests, step.Groups["id"].Value, step.Groups["name"].Value, step.Groups["step"].Value, at);
            else if (Refused.Match(said) is { Success: true } refused) Refuse(guests, refused.Groups["name"].Value, refused.Groups["why"].Value, at);
            else if (Gone.Match(said) is { Success: true } gone && guests.FirstOrDefault(g => g.SteamId == gone.Groups["id"].Value) is { } guest) guest.Last.End(at);
        }
        return guests.Where(g => g.SteamId == "" || g.SteamId != hostId).ToList();
    }

    static void Take(List<Guest> guests, string id, string name, string step, DateTime at)
    {
        var guest = guests.FirstOrDefault(g => g.SteamId == id) ?? guests.FirstOrDefault(g => g.SteamId == "" && g.Name == name);
        if (guest == null) guests.Add(guest = new Guest());
        guest.SteamId = id;
        guest.Name = name;
        if (step == "attempting to join" || guest.Tries.Count == 0)
        {
            if (guest.Tries.Count > 0) guest.Last.End(at);
            guest.Tries.Add(new JoinTry { At = at });
        }
        if (step == "allowed to join") guest.Last.Stage = JoinStage.AtTheMods;
        if (step == "attempting to join used queue") guest.Last.Stage = JoinStage.LoadingWorld;
        if (step == "fully connected") guest.Last.Stage = JoinStage.InTheWorld;
    }

    static void Refuse(List<Guest> guests, string name, string why, DateTime at)
    {
        var guest = guests.LastOrDefault(g => g.Name == name);
        if (guest == null) guests.Add(guest = new Guest { Name = name });
        if (guest.Tries.Count == 0 || guest.Last.Failed || guest.Last.Stage == JoinStage.InTheWorld) guest.Tries.Add(new JoinTry { At = at });
        guest.Last.Refusal = WordsFor(why);
        guest.Last.End(at);
    }

    static string WordsFor(string why)
    {
        if (Regex.Match(why, @"^client version \((.+?)\) does not match server version \((.+?)\)") is { Success: true } versions) return $"Their game is {versions.Groups[1].Value}, your server is {versions.Groups[2].Value}. Steam has to update one of them.";
        var known = Refusals.FirstOrDefault(r => why.Contains(r.Part)).Words;
        return known ?? $"The server said: {why}.";
    }

    public static List<MissingInvite> WithoutInvite()
    {
        if (!Directory.Exists(Logs)) return new();
        var invited = Files.ReadTrimmed(Path.Combine(Places.Zomboid, @"Lua\invited.ini"));
        if (invited == "") return new();
        var logs = Directory.GetFiles(Logs, "*_user.txt", SearchOption.AllDirectories).Where(f => File.GetLastWriteTime(f) > DateTime.Now.AddDays(-DaysAnEarlierGameCounts));
        return WithoutInvite(invited, logs.Select(ReadLog), HostId);
    }

    public static List<MissingInvite> WithoutInvite(string invited, IEnumerable<string> logs, string hostId) =>
        logs.SelectMany(log => Read(log, hostId)).Where(g => g.SteamId != "" && !invited.Contains(g.SteamId)).GroupBy(g => g.SteamId)
            .Select(same => (same.Last().Name, Played: same.SelectMany(g => g.Tries).Where(t => t.Stage == JoinStage.InTheWorld).Select(t => t.At).DefaultIfEmpty().Max()))
            .Where(g => g.Played != default).OrderByDescending(g => g.Played).Select(g => new MissingInvite { Name = g.Name, PlayedAt = g.Played }).ToList();
}
