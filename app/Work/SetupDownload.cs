using System.IO.Compression;

namespace RVFriends.Work;

static class SetupDownload
{
    const int Ready = 0, ConnectionBroke = 2, WholeTries = 3, SecondsBetweenTries = 4, SecondsWithoutData = 30;

    static string Unpacked => Places.InBase("download");
    static string Whole => Path.Combine(Unpacked, "whole");
    static string Getter => Places.InSetup(@"installer\GetChanges.ps1");
    static string Note => Places.InBase("get-changes.txt");

    static Process getting;

    public static async Task Fetch(string version, SetupRun run)
    {
        Directory.CreateDirectory(Places.Base);
        var got = version != null && File.Exists(Getter) && await FetchChanges(version, run);
        if (!got) await FetchWhole(run);
        try
        {
            await Task.Run(() => PutInPlace(got ? Path.Combine(Unpacked, "new") : Directory.GetDirectories(Whole).FirstOrDefault()));
        }
        catch when (!got)
        {
            Files.TryDelete(Unpacked);
            throw;
        }
        Files.TryDelete(Unpacked);
    }

    public static void Stop()
    {
        try { getting?.Kill(); }
        catch (Exception e) when (e is InvalidOperationException or System.ComponentModel.Win32Exception) { }
    }

    static void PutInPlace(string fresh)
    {
        if (fresh == null || !File.Exists(Path.Combine(fresh, @"installer\RVFriendsAllInOne.ps1")) || !Versions.IsValid(Files.ReadTrimmed(Path.Combine(fresh, "version.txt"))))
            throw new InvalidDataException("The download didn't contain the setup.");
        var old = Places.InBase("app.old");
        if (Directory.Exists(old)) Directory.Delete(old, true);
        if (Directory.Exists(Places.Setup)) Directory.Move(Places.Setup, old);
        try { Directory.Move(fresh, Places.Setup); }
        catch
        {
            if (Directory.Exists(old) && !Directory.Exists(Places.Setup)) Directory.Move(old, Places.Setup);
            throw;
        }
        Files.TryDelete(old);
    }

    static async Task FetchWhole(SetupRun run)
    {
        var zip = Places.InBase("download.zip");
        for (var attempt = 1; ; attempt++)
        {
            try
            {
                Files.Log($"update: the whole download starts (try {attempt})");
                await Web.Download(Places.ZipUrl, zip, SecondsWithoutData);
                Files.Log($"update: the whole download is here, {new FileInfo(zip).Length} bytes");
                Files.TryDelete(Unpacked);
                await Task.Run(() => ZipFile.ExtractToDirectory(zip, Whole));
                return;
            }
            catch (Exception e) when (attempt < WholeTries && e is System.Net.Http.HttpRequestException or OperationCanceledException or IOException or InvalidDataException)
            {
                run.Say("The whole download didn't get through, so it starts again: " + e.Message);
                Files.Log($"update: the whole download didn't get through (try {attempt}): {e.Message}");
            }
            finally { Files.TryDelete(zip); }
            await Task.Delay(TimeSpan.FromSeconds(SecondsBetweenTries));
        }
    }

    static async Task<bool> FetchChanges(string version, SetupRun run)
    {
        Files.TryDelete(Note);
        var command = $"-NoProfile -ExecutionPolicy Bypass -File \"{Getter}\" -Base \"{Places.Base.TrimEnd('\\')}\" -Version \"{version}\"";
        int code;
        try
        {
            getting = Process.Start(new ProcessStartInfo(Places.PowerShell, command) { UseShellExecute = false, CreateNoWindow = true, WorkingDirectory = Places.Base });
            while (!getting.HasExited)
            {
                if (ReadNote() is { State: "get" } now) run.ShowDownload(now.Done, now.Total, now.Words);
                await Task.Delay(250);
            }
            code = getting.ExitCode;
        }
        catch (System.ComponentModel.Win32Exception e)
        {
            Files.Log("update: could not look for what changed: " + e.Message);
            return false;
        }
        finally
        {
            getting?.Dispose();
            getting = null;
        }
        var (state, _, _, said) = ReadNote();
        var ready = code == Ready && state == "done";
        run.ShowDownload(0, 0, "");
        if (code == ConnectionBroke) throw new IOException(said);
        var line = ready ? "downloaded only what changed: " + said : $"could not get only what changed (code {code}): {said}";
        run.Say(line);
        Files.Log("update: " + line);
        return ready;
    }

    static (string State, long Done, long Total, string Words) ReadNote()
    {
        try
        {
            var parts = Files.ReadShared(Note, 4000).Split(new[] { '|' }, 4);
            if (parts.Length == 4 && long.TryParse(parts[1], out var done) && long.TryParse(parts[2], out var total)) return (parts[0], done, total, parts[3].Trim());
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }
        return ("", 0, 0, "");
    }
}
