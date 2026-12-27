namespace RVFriends.Work;

enum SetupEnd { Done = 0, Failed = 1, NotFinished = 2, NoGameFolder = 3, GameIsOpen = 4 }

enum StepState { Waiting, Now, Done, Later, Stopped }

sealed class SetupStep
{
    public readonly string Key, Title;
    public StepState State;
    public SetupStep(string key, string title) { Key = key; Title = title; }
}

// Runs installer\RVFriendsAllInOne.ps1 and reads the TAG|text lines it writes to its log file.
sealed class SetupRun
{
    static string LogFile => Places.InBase("setup-log.txt");
    static string StopFile => Places.InBase("stop-waiting.flag");
    static string RunningFile => Places.InBase("setup.pid");

    public readonly List<SetupStep> Steps = new()
    {
        new("get", "Get the latest setup"),
        new("find", "Find Steam and the game"),
        new("mods", "Download the server's mods"),
        new("loader", "Add the mod loader"),
        new("fixes", "Apply our fixes"),
        new("approve", "Approve the mods"),
        new("settings", "Set the game settings"),
    };
    public readonly List<string> Notes = new(), Lines = new();
    public readonly Dictionary<string, string> Facts = new();
    public string Failure = "", Need = "";
    public int ModsDone = -1, ModsTotal;
    public string DownloadWords = "", ModelWords = "";
    double downloaded, modelsDone;
    public bool IsUndo;
    public event Action Changed;

    long readSoFar;

    public SetupStep Current => Steps.FirstOrDefault(s => s.State == StepState.Now);
    public bool WaitsForMods => Current?.Key == "mods" && ModsTotal > 0 && ModsDone < ModsTotal;
    public bool WaitsForModels => Current?.Key == "mods" && ModelWords != "";

    static readonly Dictionary<string, int> StartsAtPercent = new() { ["get"] = 0, ["find"] = 4, ["mods"] = 8, ["loader"] = 80, ["fixes"] = 85, ["approve"] = 91, ["settings"] = 96 };

    public double Percent
    {
        get
        {
            if (Current == null) return Steps.Any(s => s.State == StepState.Waiting) ? 0 : 100;
            var start = StartsAtPercent[Current.Key];
            if (Current.Key == "get") return start + 4 * downloaded;
            if (WaitsForModels) return start + 72 * modelsDone;
            return Current.Key == "mods" && ModsTotal > 0 ? start + 72.0 * Math.Max(0, ModsDone) / ModsTotal : start;
        }
    }

    public void Enter(string key)
    {
        var at = Steps.FindIndex(s => s.Key == key);
        if (at < 0) return;
        for (var i = 0; i < at; i++) Steps[i].State = StepState.Done;
        Steps[at].State = StepState.Now;
        Changed?.Invoke();
    }

    public void ShowDownload(long done, long total, string words)
    {
        (downloaded, DownloadWords) = (total > 0 ? (double)done / total : 0, words);
        Changed?.Invoke();
    }

    public void Say(string line) => Lines.Add(line);

    public static bool EarlierRunStillWorks()
    {
        var saved = Files.ReadTrimmed(RunningFile).Split('|');
        if (saved.Length == 2 && int.TryParse(saved[0], out var id) && long.TryParse(saved[1], out var began))
        {
            try { if (Process.GetProcessById(id).StartTime.ToFileTimeUtc() == began) return true; }
            catch (Exception e) when (e is ArgumentException or InvalidOperationException or System.ComponentModel.Win32Exception) { }
        }
        Files.TryDelete(RunningFile);
        return false;
    }

    public static void StopWaiting() => Files.TryWrite(StopFile, "stop");

    public async Task<SetupEnd> Run(bool undo)
    {
        IsUndo = undo;
        if (undo) Steps.Clear();
        Files.TryWrite(LogFile, "");
        Files.TryDelete(StopFile);
        var command = $"-NoProfile -ExecutionPolicy Bypass -File \"{Places.Installer}\" -FromUpdater -Gui -LogFile \"{LogFile}\" -StopFile \"{StopFile}\"";
        if (undo) command += " -Undo";
        else command += Files.ReadTrimmed(Places.InBase("approve-java.txt")).StartsWith("n", StringComparison.OrdinalIgnoreCase) ? " -ApproveJava no" : " -ApproveJava yes";
        if (Steam.IsGameFolder(Settings.GameFolder)) command += $" -GameDir \"{Settings.GameFolder.TrimEnd('\\')}\"";

        var began = Stopwatch.StartNew();
        int code;
        using (var process = Process.Start(new ProcessStartInfo(Places.PowerShell, command) { UseShellExecute = false, CreateNoWindow = true, WorkingDirectory = Places.Base }))
        {
            Files.TryWrite(RunningFile, $"{process.Id}|{process.StartTime.ToFileTimeUtc()}");
            while (!process.HasExited)
            {
                ReadLog();
                await Task.Delay(250);
            }
            code = process.ExitCode;
        }
        ReadLog();
        Files.TryDelete(RunningFile, StopFile);
        Say("");
        Say($"(setup finished with code {code})");
        Files.Log($"{(undo ? "undo" : "setup")}: ended with code {code} after {began.Elapsed.TotalSeconds:0.0} s");

        if (Facts.TryGetValue("game", out var game) && !string.Equals(game.TrimEnd('\\'), Settings.GameFolder.TrimEnd('\\'), StringComparison.OrdinalIgnoreCase)) Settings.GameFolder = game;
        var end = code is >= 0 and <= 4 ? (SetupEnd)code : SetupEnd.Failed;
        if (end == SetupEnd.Failed && Failure == "") Failure = undo ? "Something stopped the undo before it finished." : $"The setup stopped unexpectedly (code {code}).";
        foreach (var step in Steps)
        {
            if (end == SetupEnd.Done) step.State = StepState.Done;
            else if (end == SetupEnd.NotFinished && step.Key == "mods") step.State = StepState.Later;
            else if (step.State == StepState.Now) step.State = StepState.Stopped;
        }
        return end;
    }

    void ReadLog()
    {
        string text;
        try
        {
            using var stream = Files.OpenShared(LogFile);
            if (stream.Length <= readSoFar) return;
            stream.Seek(readSoFar, SeekOrigin.Begin);
            var bytes = new byte[stream.Length - readSoFar];
            var count = stream.Read(bytes, 0, bytes.Length);
            var end = count > 0 ? Array.LastIndexOf(bytes, (byte)'\n', count - 1) : -1;
            if (end < 0) return;
            readSoFar += end + 1;
            text = Encoding.UTF8.GetString(bytes, 0, end + 1);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return; }
        foreach (var line in text.Split('\n').Select(l => l.TrimEnd('\r')).Where(l => l != "")) ReadLine(line);
        Changed?.Invoke();
    }

    internal void ReadLine(string line)
    {
        var (tag, rest) = Halves(line);
        switch (tag)
        {
            case "STEP":
                var (key, title) = Halves(rest);
                Say("");
                Say(title ?? rest);
                if (title != null) Enter(key);
                break;
            case "OK": Say("  [OK] " + rest); break;
            case "INFO": Say("  " + rest.Trim()); break;
            case "WARN":
                Say("  [!]  " + rest);
                if (!Notes.Contains(rest)) Notes.Add(rest);
                break;
            case "FAIL":
                Say("  [X]  " + rest);
                Failure = rest;
                break;
            case "NEED": Need = rest; break;
            case "DONE": break;
            case "FACT":
                var (name, value) = Halves(rest);
                if (value != null) Facts[name] = value;
                if (name == "models") ReadModels(value);
                break;
            case "PROGRESS":
                var (done, total) = Halves(rest);
                if (int.TryParse(done, out var d) && int.TryParse(total, out var t)) (ModsDone, ModsTotal) = (d, t);
                break;
            default: Say(line); break;
        }
    }

    void ReadModels(string said)
    {
        var parts = (said ?? "").Split(new[] { '|' }, 3);
        if (parts.Length < 3 || !double.TryParse(parts[0], out var done) || !double.TryParse(parts[1], out var total)) return;
        (modelsDone, ModelWords) = (total > 0 ? done / total : 0, parts[2]);
    }

    static (string, string) Halves(string text)
    {
        var bar = text.IndexOf('|');
        return bar < 1 ? (text, null) : (text.Substring(0, bar), text.Substring(bar + 1));
    }

    public string Details => string.Join("\r\n", new[]
    {
        "RV Friends app " + Places.AppVersion,
        "Version on this PC: " + Versions.Local,
        "Windows " + Environment.OSVersion.Version,
        $"Time: {DateTime.Now:yyyy-MM-dd HH:mm}",
        "----",
    }.Concat(Lines));
}
