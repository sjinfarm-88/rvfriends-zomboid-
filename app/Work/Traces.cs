namespace RVFriends.Work;

sealed class WindowsRecord
{
    public string Kind = "", Module = "";
}

sealed class NewestGame
{
    const int HoursItMatters = 12;

    public string Name;
    public DateTime StartedUtc, Ended;

    public string When => (Ended.Date == DateTime.Today ? "at " : Ended.Hour >= 18 ? "last night at " : "yesterday at ") + Ended.ToString("h:mm tt", System.Globalization.CultureInfo.InvariantCulture);

    public static NewestGame Newest()
    {
        if (!Directory.Exists(Traces.Logs)) return null;
        var log = Directory.GetFiles(Traces.Logs, "*_DebugLog.txt").OrderByDescending(File.GetLastWriteTimeUtc).FirstOrDefault();
        if (log == null || File.GetLastWriteTimeUtc(log) < DateTime.UtcNow.AddHours(-HoursItMatters)) return null;
        var name = Path.GetFileName(log).Replace("_DebugLog.txt", "");
        if (!DateTime.TryParseExact(name, "yyyy-MM-dd_HH-mm", System.Globalization.CultureInfo.InvariantCulture, System.Globalization.DateTimeStyles.AssumeLocal, out var started)) return null;
        return new NewestGame { Name = name, StartedUtc = started.ToUniversalTime(), Ended = File.GetLastWriteTime(log) };
    }
}

sealed class Traces
{
    const string Program = "ProjectZomboid64.exe";
    const long MostBytesOfALog = 40 << 20;
    const int NewestRecords = 400;

    public string Console = "", Connections = "", JavaCrash = "";
    public List<WindowsRecord> Windows = new();
    public bool IsOver;
    public Func<string, string> ModWithCode = _ => "";

    public static string Logs => Path.Combine(Places.Zomboid, "Logs");

    public bool HasRecordOfAStop => JavaCrash != "" || Windows.Count > 0;
    public const string MainThreadDied = "thrown by thread MainThread.";

    public bool EndedCleanly => Console.Contains("GameThread exited") && !Console.Contains(MainThreadDied);

    public static Traces Collect(DateTime sinceUtc, string gameFolder, bool isOver)
    {
        var console = Path.Combine(Places.Zomboid, "console.txt");
        var traces = new Traces { IsOver = isOver, Console = Text(console, sinceUtc), ModWithCode = name => NameOfModWithCode(name, gameFolder) };
        traces.Connections = ConnectionFiles().OrderByDescending(File.GetLastWriteTimeUtc).Select(f => Text(f, sinceUtc)).FirstOrDefault(IsNotTheServers) ?? "";
        if (!isOver || traces.EndedCleanly) return traces;
        traces.JavaCrash = new[] { gameFolder, Places.Zomboid }.Where(Directory.Exists).SelectMany(f => Directory.GetFiles(f, "hs_err_pid*.log")).Select(f => Text(f, sinceUtc)).FirstOrDefault(t => t != "") ?? "";
        traces.Windows = WindowsRecords(sinceUtc);
        return traces;
    }

    static string[] ConnectionFiles() => Directory.Exists(Logs) ? Directory.GetFiles(Logs, "*_connections.txt") : new string[0];
    public static DateTime LastConnectionUtc() => ConnectionFiles().Select(File.GetLastWriteTimeUtc).DefaultIfEmpty().Max();

    static bool IsNotTheServers(string connections) => connections != "" && !connections.Contains("message=\"new-incoming-connection\"");

    static string Text(string path, DateTime sinceUtc)
    {
        try { return File.Exists(path) && File.GetLastWriteTimeUtc(path) >= sinceUtc ? Files.ReadShared(path, MostBytesOfALog) : ""; }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return ""; }
    }

    static List<WindowsRecord> WindowsRecords(DateTime sinceUtc)
    {
        var found = new List<WindowsRecord>();
        try
        {
            using var log = new EventLog("Application");
            var entries = log.Entries;
            for (int at = entries.Count - 1, looked = 0; at >= 0 && looked < NewestRecords; at--, looked++)
            {
                using var entry = entries[at];
                if (entry.TimeGenerated.ToUniversalTime() < sinceUtc) break;
                if (RecordOf(entry.Source, entry.InstanceId, entry.ReplacementStrings) is { } record) found.Add(record);
            }
        }
        catch (Exception e) when (e is System.Security.SecurityException or InvalidOperationException or ArgumentException or System.ComponentModel.Win32Exception) { Files.Log("ending: Windows' own log couldn't be read: " + e.Message); }
        return found;
    }

    // Forced by Windows: "Application Error" puts program, module and code in fields 0, 3 and 6; "Windows Error Reporting" puts the kind in field 2 and the program in field 5.
    public static WindowsRecord RecordOf(string source, long id, string[] fields)
    {
        string Field(int n) => fields != null && n < fields.Length ? fields[n] ?? "" : "";
        bool IsTheGame(string program) => program.Equals(Program, StringComparison.OrdinalIgnoreCase);
        if (source == "Application Error" && (id & 0xFFFF) == 1000 && IsTheGame(Field(0))) return new WindowsRecord { Kind = "crash", Module = Field(3) };
        if (source == "Application Hang" && IsTheGame(Field(0))) return new WindowsRecord { Kind = "hang" };
        if (source != "Windows Error Reporting" || !IsTheGame(Field(5))) return null;
        return Field(2).StartsWith("AppHang", StringComparison.Ordinal) ? new WindowsRecord { Kind = "hang" } : null;
    }

    static string NameOfModWithCode(string className, string gameFolder)
    {
        if (className.StartsWith("viewpoint.", StringComparison.Ordinal)) return "Viewpoint";
        var entry = className.Split('$')[0].Replace('.', '/') + ".class";
        var folders = new List<string> { Path.Combine(Places.Zomboid, "mods") };
        var workshop = gameFolder == null ? "" : Path.GetFullPath(Path.Combine(gameFolder, @"..\..\workshop\content\108600"));
        if (Directory.Exists(workshop)) folders.AddRange(Directory.GetDirectories(workshop).Select(item => Path.Combine(item, "mods")));
        foreach (var version in folders.Where(Directory.Exists).SelectMany(Directory.GetDirectories).SelectMany(mod => Directory.GetDirectories(mod).Concat(new[] { mod })))
        {
            var java = Path.Combine(version, @"media\java");
            if (!Directory.Exists(java) || !Directory.GetFiles(java, "*.jar", SearchOption.AllDirectories).Any(jar => Holds(jar, entry))) continue;
            var info = Files.ReadTrimmed(Path.Combine(version, "mod.info"));
            var name = Regex.Match(info, @"(?m)^name=(.*?)\s*$").Groups[1].Value;
            return name != "" ? name : Path.GetFileName(Path.GetDirectoryName(version));
        }
        return "";
    }

    static bool Holds(string jar, string entry)
    {
        try
        {
            using var zip = new System.IO.Compression.ZipArchive(Files.OpenShared(jar));
            return zip.GetEntry(entry) != null;
        }
        catch (Exception e) when (e is IOException or InvalidDataException or UnauthorizedAccessException or ArgumentException) { return false; }
    }
}
