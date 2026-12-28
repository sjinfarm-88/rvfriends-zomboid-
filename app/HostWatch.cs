using System.Windows;
using RVFriends.Look;
using RVFriends.Work;

namespace RVFriends;

static class HostWatch
{
    const string Argument = "-HostWatch", OneAtATime = @"Local\RVFriendsHostWatch";
    const int GameOpensWithinSeconds = 180, OldWatchEndsWithinMilliseconds = 10000, ServerEndsWithinSeconds = 180;
    static readonly TimeSpan BetweenQuestions = Span("RVF_WATCH_SECONDS", 15 * 60), BetweenLooks = Span("RVF_WATCH_LOOK_SECONDS", 60), SignStays = TimeSpan.FromSeconds(20);

    static TimeSpan Span(string variable, int usualSeconds) => TimeSpan.FromSeconds(int.TryParse(Environment.GetEnvironmentVariable(variable), out var seconds) ? seconds : usualSeconds);

    public static void Start()
    {
        try { Process.Start(new ProcessStartInfo(Places.OwnExe, Argument) { UseShellExecute = false, WorkingDirectory = Places.Base })?.Dispose(); }
        catch (System.ComponentModel.Win32Exception e) { Files.Log("watch: mod updates aren't watched this time: " + e.Message); }
    }

    public static bool IsAskedFor(string[] arguments) => arguments.Contains(Argument);

    public static void Run()
    {
        using var only = new Mutex(false, OneAtATime);
        try { if (!only.WaitOne(OldWatchEndsWithinMilliseconds)) return; }
        catch (AbandonedMutexException) { }
        var hasPlayed = false;
        try
        {
            Process.GetCurrentProcess().PriorityClass = ProcessPriorityClass.BelowNormal;
            using var game = WaitForGame();
            if (game == null) return;
            hasPlayed = true;
            Watch(game);
        }
        catch (Exception e) { Files.Log("watch: it stopped: " + e); }
        finally { HostNews.Clear(); only.ReleaseMutex(); if (hasPlayed) KeepWorldOnceItRests(); }
    }

    static void KeepWorldOnceItRests()
    {
        for (var waited = 0; waited < ServerEndsWithinSeconds && HostWorld.IsInUse; waited++) Thread.Sleep(1000);
        HostWorld.Keep("After your game");
    }

    static Process WaitForGame()
    {
        for (var waited = 0; waited < GameOpensWithinSeconds; waited++)
        {
            if (Process.GetProcessesByName("ProjectZomboid64").OrderBy(p => p.StartTime).FirstOrDefault() is { } game) return game;
            Thread.Sleep(1000);
        }
        return null;
    }

    static void Watch(Process game)
    {
        var folder = Path.GetDirectoryName(game.MainModule.FileName);
        var news = HostNews.For(game);
        var ids = new List<string>();
        var asked = new Stopwatch();
        HostedServer server = null;
        while (!game.WaitForExit((int)BetweenLooks.TotalMilliseconds))
        {
            var seen = HostedServer.Of(folder);
            if (seen?.ProcessId != server?.ProcessId)
            {
                server = seen;
                news.Mods.Clear();
                news.Save();
                if (server == null) continue;
                ids = HostedServer.WorkshopItems(server.Name);
                Files.Log($"watch: the server started at {server.Started:HH:mm:ss}; {ids.Count} Workshop items are looked at every {BetweenQuestions.TotalMinutes:0.#} minutes");
                asked.Restart();
            }
            if (server != null && GuestSigns.Next(Guests.Now(server), DateTime.Now) is { } stuck)
            {
                Files.Log($"watch: a friend can't get in, {stuck.FailedInARow} tries: {GuestCards.Reason(stuck, news.Mods)}");
                ShowSign(game, GuestCards.SignTitle(stuck), GuestCards.SignText(stuck));
            }
            if (server == null || asked.Elapsed < BetweenQuestions) continue;
            asked.Restart();
            if (Ask(ids) is not { } items) continue;
            var fresh = news.Learn(server.Started.ToUniversalTime() - Workshop.PcClockAhead, items);
            if (fresh.Count == 0) continue;
            news.Save();
            Files.Log("watch: updated since the server started: " + string.Join(", ", fresh.Select(m => $"{m.Title} ({m.At:HH:mm})")));
            ShowSign(game, SignTitle(fresh), SignText);
        }
    }

    static List<WorkshopItem> Ask(List<string> ids)
    {
        try { return Task.Run(() => Workshop.Ask(ids)).GetAwaiter().GetResult(); }
        catch (Exception e) when (Workshop.IsNoAnswer(e))
        {
            Files.Log("watch: the Workshop gave no answer: " + (e.InnerException ?? e).Message);
            return null;
        }
    }

    static void ShowSign(Process game, string title, string text)
    {
        if (CornerSign.IsAppInFront) return;
        game.Refresh();
        if (Application.Current == null) Palette.Load(new Application { ShutdownMode = ShutdownMode.OnExplicitShutdown }.Resources);
        new CornerSign(title, text, SignEnd(Program.IsOpen)).ShowOver(game.MainWindowHandle, SignStays);
    }

    public const string SignText = "Friends inside can stay. New ones can't join until you host again.";
    public static string SignTitle(List<UpdatedMod> mods) => mods.Count == 1 ? $"{mods[0].Title} was updated at {Clock(mods[0].At)}" : $"{mods.Count} mods were updated, {mods.Last().Title} at {Clock(mods.Last().At)}";
    public static UIElement SignEnd(bool appIsOpen) => appIsOpen ? CornerSign.Keys("Alt", "Tab", "to RV Friends when it suits you") : Ui.Text("Open RV Friends when it suits you", 16, "SignInk");
    public static string Clock(DateTime at) => at.ToString("h:mm tt", System.Globalization.CultureInfo.InvariantCulture);
}
