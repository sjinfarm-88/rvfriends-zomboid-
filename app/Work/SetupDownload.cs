using System.IO.Compression;

namespace RVFriends.Work;

static class SetupDownload
{
    const int Ready = 0, ConnectionBroke = 2;

    static string Unpacked => Places.InBase("download");
    static string Getter => Places.InSetup(@"installer\GetChanges.ps1");
    static string Note => Places.InBase("get-changes.txt");

    public static async Task Fetch(string version, SetupRun run)
    {
        Directory.CreateDirectory(Places.Base);
        var old = Places.InBase("app.old");
        try
        {
            if (version == null || !File.Exists(Getter) || !await FetchChanges(version, run)) await FetchWhole();
            await Task.Run(() =>
            {
                var top = Directory.GetDirectories(Unpacked).FirstOrDefault();
                if (top == null || !File.Exists(Path.Combine(top, @"installer\RVFriendsAllInOne.ps1")) || !Versions.IsValid(Files.ReadTrimmed(Path.Combine(top, "version.txt"))))
                    throw new InvalidDataException("The download didn't contain the setup.");
                if (Directory.Exists(old)) Directory.Delete(old, true);
                if (Directory.Exists(Places.Setup)) Directory.Move(Places.Setup, old);
                try { Directory.Move(top, Places.Setup); }
                catch
                {
                    if (Directory.Exists(old) && !Directory.Exists(Places.Setup)) Directory.Move(old, Places.Setup);
                    throw;
                }
            });
        }
        finally { Files.TryDelete(Unpacked, old); }
    }

    static async Task FetchWhole()
    {
        var zip = Places.InBase("download.zip");
        try
        {
            Files.TryDelete(zip, Unpacked);
            await Web.Download(Places.ZipUrl, zip, 120);
            await Task.Run(() => ZipFile.ExtractToDirectory(zip, Unpacked));
        }
        finally { Files.TryDelete(zip); }
    }

    static async Task<bool> FetchChanges(string version, SetupRun run)
    {
        Files.TryDelete(Note);
        var command = $"-NoProfile -ExecutionPolicy Bypass -File \"{Getter}\" -Base \"{Places.Base.TrimEnd('\\')}\" -Version \"{version}\"";
        int code;
        using (var process = Process.Start(new ProcessStartInfo(Places.PowerShell, command) { UseShellExecute = false, CreateNoWindow = true, WorkingDirectory = Places.Base }))
        {
            while (!process.HasExited)
            {
                if (ReadNote() is { State: "get" } now) run.ShowDownload(now.Done, now.Total, now.Words);
                await Task.Delay(250);
            }
            code = process.ExitCode;
        }
        var said = ReadNote().Words;
        if (code == ConnectionBroke) throw new IOException(said);
        var line = code == Ready ? "Downloaded only what changed: " + said : "Taking the whole download: " + said;
        run.Say(line);
        Files.Log("update: " + line);
        return code == Ready;
    }

    static (string State, long Done, long Total, string Words) ReadNote()
    {
        try
        {
            var parts = Files.ReadShared(Note, 4000).Split(new[] { '|' }, 4);
            if (parts.Length == 4 && long.TryParse(parts[1], out var done) && long.TryParse(parts[2], out var total)) return (parts[0], done, total, parts[3]);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }
        return ("", 0, 0, "");
    }
}
