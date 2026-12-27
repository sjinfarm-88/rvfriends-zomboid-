using System.Web.Script.Serialization;

namespace RVFriends.Work;

// Runs one job of the PowerShell app without its window: the request goes in as a file, the answer comes back as one.
static class HostTask
{
    const int MostSeconds = 300;
    static readonly SemaphoreSlim OneAnswerAtATime = new(1);

    public static bool IsThere => File.Exists(OldApp.Script) && File.ReadLines(OldApp.Script).Take(5).Any(line => line.StartsWith("param(") && line.Contains("$HostTask"));

    public static bool IsExpected(Exception e) => e is IOException or UnauthorizedAccessException or TimeoutException or InvalidOperationException or ArgumentException or System.ComponentModel.Win32Exception;

    public static async Task<HostDesk> Look() => HostDesk.Read(await Run("look"));
    public static async Task<DeskChecks> Check() => HostDesk.ReadChecks(await Run("checks"));
    public static Task AskFirst(bool ask) => RunInTurn("ask-first", ("ask", ask));
    public static Task Answer(IEnumerable<HostTest> tests, bool yes) => RunInTurn("answer", ("yes", yes), ("tests", tests.Select(t => new { id = t.Id, sha256 = t.Sha }).ToArray()));
    public static async Task<HostStart> Start(DeskChecks checks) => HostStart.Read(await Run("start", ("button", "Host now"), ("checked", checks != null), ("skipped", checks?.Skipped ?? new())));

    static async Task RunInTurn(string task, params (string Name, object Value)[] with)
    {
        await OneAnswerAtATime.WaitAsync();
        try { await Run(task, with); }
        finally { OneAnswerAtATime.Release(); }
    }

    static async Task<string> Run(string task, params (string Name, object Value)[] with)
    {
        OldApp.Refresh();
        var name = Places.InBase($@"host-tasks\{task}-{Guid.NewGuid():N}");
        var (ask, answer) = (name + ".json", name + ".answer.json");
        var request = new Dictionary<string, object> { ["task"] = task, ["answer"] = answer, ["game_dir"] = Steam.GameFolder ?? "" };
        foreach (var (key, value) in with) request[key] = value;
        try
        {
            Files.Write(ask, new JavaScriptSerializer().Serialize(request));
            using var process = Process.Start(new ProcessStartInfo(Places.PowerShell, $"-NoProfile -ExecutionPolicy Bypass -File \"{OldApp.Script}\" -HostTask \"{ask}\"") { UseShellExecute = false, CreateNoWindow = true, WorkingDirectory = Places.Base });
            if (!await Task.Run(() => process.WaitForExit(MostSeconds * 1000)))
            {
                process.Kill();
                throw new TimeoutException($"It gave no answer within {MostSeconds / 60} minutes.");
            }
            if (!File.Exists(answer)) throw new InvalidOperationException($"It ended without an answer (code {process.ExitCode}). The app's log says why.");
            var text = File.ReadAllText(answer);
            if (HostDesk.Parse(text).TryGetValue("trouble", out var trouble) && trouble is string { Length: > 0 } why) throw new InvalidOperationException(why);
            return text;
        }
        finally { Files.TryDelete(ask, answer); }
    }
}
