using System.ComponentModel;
using System.Management;

namespace RVFriends.Work;

sealed class HostedServer
{
    public const string UsualName = "RVFriendsSPMP";
    const int NewestLogBytes = 16 << 20;
    static readonly Regex Saved = new(@"^\[(\d\d-\d\d-\d\d \d\d:\d\d:\d\d)[^\]\n]*\] LOG +: General +[^>\n]*> Saving finish\s*$", RegexOptions.Multiline | RegexOptions.Compiled);

    public int ProcessId;
    public DateTime Started;

    public static bool IsRunning => Steam.GameFolder is { } folder && Of(folder) != null;

    public static HostedServer Of(string gameFolder)
    {
        var java = Path.Combine(gameFolder, @"jre64\bin\java.exe");
        HostedServer found = null;
        foreach (var process in Process.GetProcessesByName("java"))
            using (process)
            {
                try { if (string.Equals(process.MainModule.FileName, java, StringComparison.OrdinalIgnoreCase)) found = new HostedServer { ProcessId = process.Id, Started = process.StartTime }; }
                catch (Exception e) when (e is Win32Exception or InvalidOperationException) { }
            }
        return found;
    }

    public string Name
    {
        get
        {
            try
            {
                using var search = new ManagementObjectSearcher($"SELECT CommandLine FROM Win32_Process WHERE ProcessId = {ProcessId}");
                var line = search.Get().Cast<ManagementBaseObject>().Select(p => p["CommandLine"] as string).FirstOrDefault() ?? "";
                if (Regex.Match(line, "-servername (?:\"([^\"]+)\"|(\\S+))") is { Success: true } said) return said.Groups[1].Value + said.Groups[2].Value;
            }
            catch (Exception e) when (e is ManagementException or System.Runtime.InteropServices.COMException or UnauthorizedAccessException) { Files.Log("watch: the server's name couldn't be read: " + e.Message); }
            return UsualName;
        }
    }

    public static List<string> WorkshopItems(string serverName = UsualName)
    {
        var line = Regex.Match(Files.ReadTrimmed(Path.Combine(Places.Zomboid, "Server", serverName + ".ini")), @"^WorkshopItems=(.*)$", RegexOptions.Multiline);
        return line.Groups[1].Value.Split(';').Select(id => id.Trim()).Where(id => Regex.IsMatch(id, @"^\d+$")).Distinct().ToList();
    }

    public static DateTime? LastSave()
    {
        var logs = Path.Combine(Places.Zomboid, "Logs");
        try
        {
            var newest = Directory.GetFiles(logs, "*_DebugLog-server.txt").OrderByDescending(File.GetLastWriteTimeUtc).FirstOrDefault();
            if (newest == null) return null;
            var last = Saved.Matches(Files.ReadShared(newest, NewestLogBytes)).Cast<Match>().LastOrDefault();
            return last != null && DateTime.TryParseExact(last.Groups[1].Value, "dd-MM-yy HH:mm:ss", System.Globalization.CultureInfo.InvariantCulture, System.Globalization.DateTimeStyles.None, out var at) ? at : null;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return null; }
    }
}
