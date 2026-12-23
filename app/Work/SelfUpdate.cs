using System.Web.Script.Serialization;

namespace RVFriends.Work;

static class SelfUpdate
{
    const int CheckSeconds = 10, DownloadSeconds = 180, TryOutMilliseconds = 60000;

    static string Fresh => Places.InBase("RVFriends.next.exe");
    static string Previous => Places.InBase("RVFriends.previous.exe");

    // True when a newer app took this one's place and was started: this copy then has to close.
    public static async Task<bool> Run(Action<string> onFound)
    {
        try
        {
            var feed = new JavaScriptSerializer().Deserialize<Dictionary<string, string>>(await Web.Text(Places.AppFeed + "/app.json", CheckSeconds));
            if (feed == null || !feed.TryGetValue("version", out var version) || !feed.TryGetValue("sha256", out var sha256)) return false;
            if (!Regex.IsMatch(version, @"^\d+\.\d+\.\d+$") || !Versions.IsNewer(version, Places.AppVersion)) return false;
            onFound(version);
            await Web.Download(Places.AppFeed + "/RVFriends.exe", Fresh, DownloadSeconds);
            if (!string.Equals(Files.Sha256(Fresh), sha256, StringComparison.OrdinalIgnoreCase)) throw new InvalidDataException("the download is not the file it should be");
            if (!await Task.Run(StartsHere)) throw new InvalidOperationException("the new app does not start on this PC");
            Swap();
            Files.Log($"app: updated itself from {Places.AppVersion} to {version}");
            Process.Start(new ProcessStartInfo(Places.HomeExe, $"-After {Process.GetCurrentProcess().Id}") { UseShellExecute = false, WorkingDirectory = Places.Base });
            return true;
        }
        catch (Exception e)
        {
            Files.Log("app: no update of the app itself: " + e.Message);
            Files.TryDelete(Fresh);
            if (!File.Exists(Places.HomeExe) && File.Exists(Previous)) File.Move(Previous, Places.HomeExe);
            return false;
        }
    }

    static bool StartsHere()
    {
        using var tryOut = Process.Start(new ProcessStartInfo(Fresh, "-TryOut") { UseShellExecute = false });
        if (tryOut.WaitForExit(TryOutMilliseconds)) return tryOut.ExitCode == 0;
        tryOut.Kill();
        return false;
    }

    // Windows lets a program that runs be renamed, not overwritten.
    static void Swap()
    {
        if (File.Exists(Previous)) File.Delete(Previous);
        File.Move(Places.HomeExe, Previous);
        File.Move(Fresh, Places.HomeExe);
    }

    public static void ClearUp(string startedAfter)
    {
        if (int.TryParse(startedAfter, out var id))
        {
            try { Process.GetProcessById(id).WaitForExit(15000); }
            catch (Exception e) when (e is ArgumentException or InvalidOperationException) { }
        }
        Files.TryDelete(Previous, Fresh);
    }

    // A download started from the Downloads folder puts a copy of itself in place and hands over to it.
    public static bool MoveIn()
    {
        if (Places.IsAtHome) return false;
        try
        {
            Directory.CreateDirectory(Places.Base);
            var there = File.Exists(Places.HomeExe) ? FileVersionInfo.GetVersionInfo(Places.HomeExe).ProductVersion?.Split('+')[0] : null;
            if (there == null || !Versions.IsNewer(there, Places.AppVersion)) Files.CopyContent(Places.OwnExe, Places.HomeExe);
            Process.Start(new ProcessStartInfo(Places.HomeExe) { UseShellExecute = false, WorkingDirectory = Places.Base });
            return true;
        }
        catch (Exception e)
        {
            Files.Log("app: could not move in: " + e.Message);
            return false;
        }
    }
}
