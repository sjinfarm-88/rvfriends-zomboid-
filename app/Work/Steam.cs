using Microsoft.Win32;

namespace RVFriends.Work;

enum SteamState { Missing, Closed, LoggedOut, Ready }

static class Steam
{
    public static string Folder
    {
        get
        {
            foreach (var (key, name) in new[] {
                (@"HKEY_CURRENT_USER\Software\Valve\Steam", "SteamPath"),
                (@"HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Valve\Steam", "InstallPath"),
                (@"HKEY_LOCAL_MACHINE\SOFTWARE\Valve\Steam", "InstallPath") })
            {
                var folder = (Registry.GetValue(key, name, null) as string)?.Replace('/', '\\');
                if (!string.IsNullOrEmpty(folder) && Directory.Exists(folder)) return folder;
            }
            return null;
        }
    }

    // A Steam closed by force leaves its number and account behind, so the number must be a Steam that runs now.
    public static SteamState State
    {
        get
        {
            var running = Process.GetProcessesByName("steam");
            if (running.Length == 0) return Folder == null ? SteamState.Missing : SteamState.Closed;
            const string active = @"HKEY_CURRENT_USER\Software\Valve\Steam\ActiveProcess";
            var user = Convert.ToInt64(Registry.GetValue(active, "ActiveUser", 0) ?? 0);
            var process = Convert.ToInt64(Registry.GetValue(active, "pid", 0) ?? 0);
            return user != 0 && running.Any(p => p.Id == process) ? SteamState.Ready : SteamState.LoggedOut;
        }
    }

    public static bool IsGameFolder(string folder) => !string.IsNullOrEmpty(folder) && File.Exists(Path.Combine(folder, "ProjectZomboid64.exe"));

    public static string GameFolder
    {
        get
        {
            if (IsGameFolder(Settings.GameFolder)) return Settings.GameFolder;
            var steam = Folder;
            if (steam == null) return null;
            var libraries = new List<string> { steam };
            var list = Path.Combine(steam, @"steamapps\libraryfolders.vdf");
            if (File.Exists(list))
                libraries.AddRange(Regex.Matches(File.ReadAllText(list), "\"path\"\\s+\"([^\"]+)\"").Cast<Match>().Select(m => m.Groups[1].Value.Replace(@"\\", @"\")));
            return libraries.Select(l => Path.Combine(l, @"steamapps\common\ProjectZomboid")).FirstOrDefault(IsGameFolder);
        }
    }

    public static bool IsGameRunning => Process.GetProcessesByName("ProjectZomboid64").Length + Process.GetProcessesByName("ProjectZomboid32").Length > 0;

    public static void AskGameToClose()
    {
        foreach (var game in Process.GetProcessesByName("ProjectZomboid64").Concat(Process.GetProcessesByName("ProjectZomboid32")))
            using (game) Files.Log("host: the game was asked to close: " + (game.CloseMainWindow() ? "yes" : "it has no window that listens"));
    }

    public static bool Open()
    {
        var program = Folder == null ? "" : Path.Combine(Folder, "steam.exe");
        if (!File.Exists(program)) return false;
        try { Process.Start(new ProcessStartInfo(program) { UseShellExecute = false, WorkingDirectory = Folder })?.Dispose(); return true; }
        catch (System.ComponentModel.Win32Exception e) { Files.Log("host: Steam couldn't be opened: " + e.Message); return false; }
    }

    public static void StartGame(string joinAddress) =>
        Process.Start(joinAddress == null ? $"steam://rungameid/{Places.GameId}" : $"steam://run/{Places.GameId}//{Uri.EscapeDataString("+connect " + joinAddress)}/");
}
