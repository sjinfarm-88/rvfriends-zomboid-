using RVFriends.Work;

namespace RVFriends;

// Hosting: asks about new tests, waits for Steam, then lets the tested PowerShell part start the game.
sealed partial class Flow
{
    const int LoginLooksInARow = 3, SecondsBetweenLooks = 2, SecondsBetweenGuests = 10, AskWhenOpenedSeconds = 45, AskWhenOpenSeconds = 15, ClosesWithinSeconds = 90;

    public static readonly bool ClosesTheGame = Environment.GetEnvironmentVariable("RVF_SAVE_AND_RESTART") == "1";

    bool stopsWaiting, steamIsReadyBySay, watches, looksForNews, modsAreOld;
    int looks;
    (int? Server, DateTime Invites) guestsOf;
    readonly Stopwatch guestsSeen = Stopwatch.StartNew();
    readonly HashSet<string> putOff = new();
    string lastSeenReport;

    public void LookAtHosting()
    {
        if (Demo.On || !IsHost || !HostTask.IsThere) return;
        _ = LoadDesk();
        LoadChecks();
        if (!watches) WatchWhileShown();
    }

    async void WatchWhileShown()
    {
        watches = true;
        do
        {
            await Task.Delay(3000);
            var page = shell.Hosting;
            if (page.GameIsOpen != Steam.IsGameRunning) { page.GameIsOpen = !page.GameIsOpen; page.Redraw(); }
            var report = page.Desk?.NewestReport();
            if (report == page.Desk?.Last?.File || report == lastSeenReport) continue;
            lastSeenReport = report;
            await LoadDesk();
        }
        while (shell.Page == Page.Hosting);
        watches = false;
    }

    async Task LoadDesk()
    {
        var page = shell.Hosting;
        page.GameIsOpen = Steam.IsGameRunning;
        try { page.Desk = await HostTask.Look(); }
        catch (Exception e) when (HostTask.IsExpected(e)) { Files.Log("hosting: the page couldn't be filled: " + e.Message); }
        page.Redraw();
    }

    public async void LoadChecks()
    {
        if (Demo.On) return;
        var page = shell.Hosting;
        var look = ++looks;
        page.Checks = null;
        page.Redraw();
        DeskChecks checks;
        try { checks = await HostTask.Check(); }
        catch (Exception e) when (HostTask.IsExpected(e))
        {
            checks = new DeskChecks { Rows = { new DeskRow { Place = "mods", Glyph = Glyph.Warn, Text = "The checks before hosting could not run", More = e.Message } }, CopyText = "RV Friends: the checks before hosting could not run: " + e.Message };
        }
        if (look != looks) return;
        page.Checks = checks;
        page.Redraw();
    }

    public async void AnswerTest(HostTest test, bool yes)
    {
        test.State = yes ? "on" : "off";
        if (!Demo.On) await Tell(() => HostTask.Answer(new[] { test }, yes));
    }

    public async void AskBeforeTests(bool ask)
    {
        shell.Hosting.Desk.AsksFirst = ask;
        if (!Demo.On) await Tell(() => HostTask.AskFirst(ask));
    }

    static async Task Tell(Func<Task> tell)
    {
        try { await tell(); }
        catch (Exception e) when (HostTask.IsExpected(e)) { Files.Log("hosting: an answer about a test couldn't be kept: " + e.Message); }
    }

    public void AnswerNewTests(List<HostTest> tests, bool yes) => Do(async () =>
    {
        await Tell(() => HostTask.Answer(tests, yes));
        await HostNow(false);
    });

    public void HostAnyway() => steamIsReadyBySay = true;
    public void CancelHosting() => stopsWaiting = true;

    async Task HostNow(bool asksAboutTests)
    {
        var page = shell.Hosting;
        if (Steam.IsGameRunning) { page.GameIsOpen = true; screens.GameRunsAlready(); return; }
        if (HostedServer.IsRunning && !await IsOver(() => HostedServer.IsRunning, screens.HostWaitsForServer)) return;
        if (modsAreOld && !await GetNewVersions()) return;
        if (asksAboutTests)
        {
            try { page.Desk = await HostTask.Look(); }
            catch (Exception e) when (HostTask.IsExpected(e)) { Files.Log("hosting: the tests couldn't be looked up: " + e.Message); }
            var fresh = page.Desk?.Tests.Where(t => t.State == "new").ToList() ?? new();
            if (fresh.Count > 0) { screens.HostAsksAboutTests(fresh); return; }
        }
        var game = Steam.GameFolder;
        if (game == null) { screens.HostNeedsGameFolder(); return; }
        if (!File.Exists(Path.Combine(game, "ZombieBuddy.jar")) || !File.Exists(Path.Combine(game, "zbNative.dll"))) { screens.HostNeedsLoader(); return; }
        if (!await SteamIsReady()) return;
        await StartHosting();
    }

    async Task<bool> IsOver(Func<bool> stillRuns, Action<bool> show)
    {
        stopsWaiting = false;
        show(false);
        var began = Stopwatch.StartNew();
        var isSlow = false;
        while (stillRuns())
        {
            if (stopsWaiting) { Files.Log("host: the wait for the game and its server was called off"); screens.Ready(); return false; }
            if (!isSlow && began.Elapsed.TotalSeconds > ClosesWithinSeconds) show(isSlow = true);
            await Task.Delay(500);
        }
        return true;
    }

    async Task<bool> GetNewVersions()
    {
        modsAreOld = false;
        shell.Open(Page.Home);
        await SetUp(false);
        return screens.IsReady;
    }

    async Task<bool> SteamIsReady()
    {
        steamIsReadyBySay = stopsWaiting = false;
        if (Steam.State == SteamState.Ready) return true;
        var opensIt = Steam.State != SteamState.LoggedOut;
        if (opensIt && !Steam.Open()) { screens.HostNeedsSteam(); return false; }
        Files.Log("host: Steam isn't ready, waiting for it" + (opensIt ? " after opening it" : ""));
        screens.HostWaitsForSteam(opensIt);
        var began = Stopwatch.StartNew();
        var hasAsked = false;
        // A Steam that restarts shows its new number next to the old account for a moment, so one look isn't enough.
        for (var good = 0; good < LoginLooksInARow; good = Steam.State == SteamState.Ready ? good + 1 : 0)
        {
            for (var wait = 0; wait < SecondsBetweenLooks * 5 && !stopsWaiting && !steamIsReadyBySay; wait++) await Task.Delay(200);
            if (stopsWaiting) { screens.Ready(); return false; }
            if (steamIsReadyBySay && Steam.State != SteamState.Closed) { Files.Log("host: starting on the word of the person at the PC that Steam is ready"); return true; }
            if (hasAsked || good > 0 || began.Elapsed.TotalSeconds < (opensIt ? AskWhenOpenedSeconds : AskWhenOpenSeconds)) continue;
            hasAsked = true;
            steamIsReadyBySay = false;
            screens.HostAsksAboutSteam();
        }
        return true;
    }

    async Task StartHosting()
    {
        var log = new GameLog();
        screens.Starting(false, StartStage.Checking, 0, new HostStart());
        var worldTrouble = await Task.Run(() => HostWorld.Keep("Before hosting"));
        if (HostWorld.IsHalfway)
        {
            screens.Problem("Your world isn't back in its place yet", worldTrouble + " It is safe in " + HostWorld.Copies.Work + ". If you hosted now, the game would make a new world.", () => Play(false));
            return;
        }
        HostStart start;
        try { start = await HostTask.Start(shell.Hosting.Checks); }
        catch (Exception e) when (HostTask.IsExpected(e)) { start = new HostStart { Problem = e.Message }; }
        if (start.Problem != "")
        {
            Files.Log("host: the game couldn't be started: " + start.Problem);
            screens.Problem("The game couldn't be started", start.Problem, () => Play(false));
            return;
        }
        start.WorldTrouble = worldTrouble;
        Settings.PlayedVersion = Versions.Local;
        putOff.Clear();
        HostWatch.Start();
        Follow(log, false, start);
    }

    async void LookForNewsNowAndThen()
    {
        if (looksForNews || !IsHost) return;
        looksForNews = true;
        while (!shell.ClosesForGood)
        {
            await Task.Delay(SecondsBetweenLooks * 1000);
            var isBusyElsewhere = shell.IsActive && shell.Page is not (Page.Home or Page.Hosting);
            if (!IsWorking && !isBusyElsewhere) LookForNews();
            if (guestsSeen.Elapsed.TotalSeconds >= SecondsBetweenGuests) await LookForGuests();
        }
    }

    async Task LookForGuests()
    {
        guestsSeen.Restart();
        var cards = shell.Hosting.Guests;
        var was = cards.Key;
        var game = Steam.GameFolder ?? "";
        var server = await Task.Run(() => HostedServer.Of(game));
        var now = (server?.ProcessId, Guests.InvitesChanged);
        if (now != guestsOf) cards.WithoutInvite = server == null ? new() : await Task.Run(() => Guests.WithoutInvite());
        guestsOf = now;
        cards.Guests = await Task.Run(() => Guests.Now(server));
        cards.Updated = HostNews.Now()?.Mods ?? new();
        if (cards.Key != was) shell.Hosting.Redraw();
    }

    void LookForNews()
    {
        var page = shell.Hosting;
        var news = HostNews.Now();
        if (news?.Mods.All(m => putOff.Contains(m.Key)) == true) news = null;
        if (news?.Keys == page.News?.Keys) return;
        page.News = news;
        if (news == null) { if (shell.Page == Page.Hosting) LookAtHosting(); return; }
        Files.Log("host: the app shows what was updated since the server started: " + string.Join(", ", news.Mods.Select(m => m.Title)));
        page.LastSave = HostedServer.LastSave();
        page.GameIsOpen = modsAreOld = true;
        shell.Open(Page.Hosting);
        if (page.Desk == null && HostTask.IsThere) _ = LoadDesk();
    }

    public void NotNow()
    {
        var page = shell.Hosting;
        putOff.UnionWith(page.News.Mods.Select(m => m.Key));
        page.News = null;
        page.Redraw();
        LookAtHosting();
    }

    public void SaveAndRestart() => Do(async () =>
    {
        Files.Log("host: Save and restart was pressed");
        shell.Hosting.News = null;
        var asked = DateTime.Now;
        Steam.AskGameToClose();
        if (!await IsOver(() => Steam.IsGameRunning || HostedServer.IsRunning, screens.Restarting)) return;
        var saved = HostedServer.LastSave();
        Files.Log($"host: the game and its server are closed; the server's last save: {saved?.ToString("s") ?? "not found"}");
        if (!await GetNewVersions()) return;
        if (saved >= asked.AddSeconds(-1)) await HostNow(false);
        else screens.HostDidNotSee(saved);
    });

    public void HostAgain() => Do(() => HostNow(false));

    public async void LookAtWorld()
    {
        if (Demo.On || !IsHost) return;
        var view = await Task.Run(HostWorld.Look);
        shell.World.View = view;
        shell.World.Redraw();
    }

    public void AskToGoBack(WorldCopy copy) { if (!IsWorking) screens.AskToGoBack(copy, shell.World.View); }

    public void GoBack(WorldCopy copy) => Do(async () =>
    {
        screens.GoingBack(copy);
        try
        {
            if (await Task.Run(() => HostWorld.IsInUse)) { screens.GameRunsAlready(); return; }
            screens.WentBack(copy, await Task.Run(() => HostWorld.PutBack(copy)));
        }
        catch (Exception e) when (HostWorld.IsExpected(e))
        {
            Files.Log("world: going back didn't work: " + e);
            if (HostWorld.IsHalfway) screens.Problem("Your world isn't back in its place yet", $"It is safe in {HostWorld.Copies.Work}. {e.Message}", () => Do(PutWorldInPlace));
            else screens.DidNotGoBack(e.Message);
        }
    });

    async Task PutWorldInPlace()
    {
        var trouble = await Task.Run(() => HostWorld.Keep("When you opened RV Friends"));
        if (HostWorld.IsHalfway) screens.Problem("Your world isn't back in its place yet", $"It is safe in {HostWorld.Copies.Work}. {trouble}", () => Do(PutWorldInPlace));
        else screens.Ready();
    }
}
