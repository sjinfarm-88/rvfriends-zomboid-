using System.IO.Compression;
using System.Management;

namespace RVFriends.Work;

static class Report
{
    const long MostBytesPerLog = 20 << 20;
    static readonly UTF8Encoding PlainUtf8 = new(false);

    public static string Make(string what, string note, string toFolder)
    {
        var file = Path.Combine(toFolder, "RVFriends-report.zip");
        for (var i = 2; File.Exists(file); i++) file = Path.Combine(toFolder, $"RVFriends-report-{i}.zip");
        using var zip = ZipFile.Open(file, ZipArchiveMode.Create);
        Add(zip, "what-happened.txt", $"{what}\r\n{DateTime.Now:yyyy-MM-dd HH:mm}\r\n\r\n{note}\r\n");
        Add(zip, "this-pc.txt", ThisPc());
        foreach (var path in Logs().Where(File.Exists))
        {
            try { Add(zip, Path.GetFileName(path), Files.ReadShared(path, MostBytesPerLog)); }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException) { Add(zip, Path.GetFileName(path) + ".missing.txt", e.Message); }
        }
        return file;
    }

    static IEnumerable<string> Logs()
    {
        yield return Places.InBase("app-log.txt");
        yield return Places.InBase("setup-log.txt");
        yield return Path.Combine(Places.Zomboid, "console.txt");
        yield return Path.Combine(Places.Zomboid, @"mods\default.txt");
        yield return Path.Combine(Places.UserFolder, @".zombie_buddy\mod_approvals.json");
        var logs = Path.Combine(Places.Zomboid, "Logs");
        if (!Directory.Exists(logs)) yield break;
        var newest = Directory.GetFiles(logs, "*_DebugLog*.txt").OrderByDescending(File.GetLastWriteTimeUtc).Take(2);
        foreach (var log in newest) yield return log;
    }

    static void Add(ZipArchive zip, string name, string text)
    {
        using var writer = new StreamWriter(zip.CreateEntry(name).Open(), PlainUtf8);
        writer.Write(WithoutPrivateParts(text));
    }

    public static string WithoutPrivateParts(string text)
    {
        text = Regex.Replace(text, @"(?i)([\\/]+users[\\/]+)[^\\/""\r\n]+", "$1(name)");
        foreach (var name in new[] { Environment.UserName, Environment.MachineName, Path.GetFileName(Places.UserFolder) }.Where(n => n?.Length > 2).Distinct())
            text = Regex.Replace(text, $@"(?i)(?<![\p{{L}}\p{{Nd}}]){Regex.Escape(name)}(?![\p{{L}}\p{{Nd}}])", "(name)");
        text = Regex.Replace(text, @"(?<![\d.])(?:(?:25[0-5]|2[0-4]\d|1?\d?\d)\.){3}(?:25[0-5]|2[0-4]\d|1?\d?\d)(?![\d.]*\d)", "(address)");
        text = Regex.Replace(text, @"(?i)(password[^\r\n=:|]{0,20}[=:|]\s*)[^\s,;]+", "$1(left out)");
        return Regex.Replace(text, @"(?<!\d)7656119\d{10}(?!\d)", "(Steam account)");
    }

    static string ThisPc()
    {
        var changes = Versions.ReadChanges(Files.ReadTrimmed(Places.InSetup("CHANGES.txt")));
        var lines = new List<string>
        {
            "RV Friends app: " + Places.AppVersion,
            $"Setup: {Versions.Local} downloaded, {Versions.SetUp} finished",
            "Game: " + Files.ReadTrimmed(Path.Combine(Places.Zomboid, "version.txt")),
            "Windows: " + Ask("Win32_OperatingSystem", "Caption", "Version"),
            "Memory: " + (long.TryParse(Ask("Win32_ComputerSystem", "TotalPhysicalMemory"), out var bytes) ? $"{bytes / 1073741824.0:0} GB" : "?"),
            "Processor: " + Ask("Win32_Processor", "Name"),
            "Graphics card: " + Ask("Win32_VideoController", "Name", "DriverVersion"),
            "Steam: " + Steam.State,
            "",
            "Our mods:",
        };
        lines.AddRange(ModList.Read(Places.Setup, changes).Select(m => $"  {m.Name} {m.Version}"));
        return string.Join("\r\n", lines);
    }

    static string Ask(string about, params string[] names)
    {
        try
        {
            using var search = new ManagementObjectSearcher($"SELECT {string.Join(",", names)} FROM {about}");
            return string.Join("; ", search.Get().Cast<ManagementBaseObject>().Select(o => string.Join(" ", names.Select(n => o[n]))));
        }
        catch (Exception e) when (e is ManagementException or System.Runtime.InteropServices.COMException or UnauthorizedAccessException) { return "?"; }
    }
}
