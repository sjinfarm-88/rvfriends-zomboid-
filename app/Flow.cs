using System.Windows;
using System.Windows.Forms;
using RVFriends.Work;

namespace RVFriends;

// What happens between opening the app and standing in the game. Each step ends by showing one screen.
sealed partial class Flow
{
    const int VersionSeconds = 25, VersionSecondsBeforePlay = 8, GameOpensWithinSeconds = 180, VersionTries = 4, LongestVersionTrySeconds = 16, SecondsBetweenTries = 3, LooksForWindowsRecord = 4;

    readonly Shell shell;
    readonly Screens screens;
    NotifyIcon notice;
    string wanted;
    int rounds;
    (NewestGame Game, Ending Ending)? lastGame;

    public SetupRun Run { get; private set; } = new();
    public bool IsWorking { get; private set; }
    public bool FollowsGame { get; private set; }
    public DateTime CheckedAt { get; private set; }
    public bool IsHost => Demo.On ? Demo.IsHost : Places.IsHostPc;

    public Flow(Shell shell)
    {
        this.shell = shell;
        screens = new Screens(this, shell);
    }

    public async void Do(Func<Task> work)
    {
        if (Demo.On || IsWorking) return;
        IsWorking = true;
        try { await work(); }
        catch (Exception e)
        {
            Files.Log("ERROR " + e);
            Run.Say("App error: " + e.Message);
            screens.Problem("Something went wrong in the app", e.Message, Check);
        }
        finally
        {
            IsWorking = false;
            if (!shell.IsVisible && !shell.ClosesForGood) TellItIsDone();
        }
    }

    public void Check() => Do(CheckNow);
    public void Repair() => Do(() => SetUp(false));
    public void Undo() => Do(() => SetUp(true));
    public void Install(bool approveMods) => Do(async () =>
    {
        Files.TryWrite(Places.InBase("approve-java.txt"), approveMods ? "yes" : "no");
        await FetchAndSetUp(false);
    });
    public void FetchAgain() => Do(() => FetchAndSetUp(false));
    public void Play(bool join) => Do(() => PlayNow(join));
    public void PlayAnyway() => Do(() => PlayNow(true, false));
    public void GetThemAndPlay() => Do(async () =>
    {
        await SetUp(false);
        if (screens.IsReady) await PlayNow(true, false);
    });

    async Task CheckNow()
    {
        await WaitForEarlierRun();
        LookForNewsNowAndThen();
        await LookAtLastGame();
        if (IsHost) _ = Task.Run(HostWorld.TakeOver);
        if (IsHost && HostNews.Now() != null) { screens.GameRunsAlready(); LookForNews(); return; }
        screens.Checking();
        if (Places.IsAtHome && await SelfUpdate.Run(screens.UpdatingApp)) { shell.CloseForGood(); return; }

        var (here, setUp) = (Versions.Local, Versions.SetUp);
        var newest = await NewestVersion(LongestVersionTrySeconds, VersionTries);
        if (newest == null) { screens.Offline(setUp != ""); return; }
        CheckedAt = DateTime.Now;
        Files.Log($"check: GitHub has version {newest}; on this PC: downloaded {Or(here)}, set up {Or(setUp)}");
        if (setUp == "") screens.Welcome();
        else if (!File.Exists(Places.Installer) || Versions.IsNewer(newest, here)) await Update(newest);
        else await SetUp(false);
    }

    static string Or(string version) => version == "" ? "none" : version;

    static async Task<string> NewestVersion(int seconds, int tries = 1)
    {
        for (var attempt = 1; attempt <= tries; attempt++)
        {
            if (attempt > 1) await Task.Delay(TimeSpan.FromSeconds(SecondsBetweenTries));
            try
            {
                var version = (await Web.Text(Places.RawUrl + "/version.txt", seconds * attempt / tries)).Trim();
                if (Versions.IsValid(version)) return version;
                Files.Log($"check: GitHub gave something that is no version (try {attempt})");
            }
            catch (Exception e) when (e is System.Net.Http.HttpRequestException or OperationCanceledException or IOException) { Files.Log($"check: no version came from GitHub (try {attempt}): {(e.InnerException ?? e).Message}"); }
        }
        return null;
    }

    async Task Update(string newest)
    {
        if (IsHost) await Task.Run(() => HostWorld.Keep("Before update " + newest));
        var news = new List<Change>();
        try { news = Versions.ReadChanges(await Web.Text(Places.RawUrl + "/CHANGES.txt", VersionSeconds), Versions.Local); }
        catch (Exception e) when (e is System.Net.Http.HttpRequestException or OperationCanceledException or IOException) { Files.Log("check: no change notes came: " + e.Message); }
        await FetchAndSetUp(false, () => screens.Updating(newest, news), newest);
    }

    async Task WaitForEarlierRun()
    {
        if (!SetupRun.EarlierRunStillWorks()) return;
        screens.FinishingUp();
        while (SetupRun.EarlierRunStillWorks()) await Task.Delay(1000);
    }

    void NewRun()
    {
        Run = new SetupRun();
        Run.Changed += () => shell.Refresh(Run.Percent);
    }

    async Task FetchAndSetUp(bool undo, Action show = null, string newest = null)
    {
        NewRun();
        (show ?? screens.Working)();
        Run.Enter("get");
        try { await SetupDownload.Fetch(wanted = newest ?? (File.Exists(Places.Installer) ? await NewestVersion(VersionSeconds) : null) ?? wanted, Run); }
        catch (Exception e) when (e is System.Net.Http.HttpRequestException or OperationCanceledException or IOException or UnauthorizedAccessException or InvalidDataException)
        {
            Run.Say("Download problem: " + e);
            Files.Log("update: the download failed: " + e.Message);
            screens.Problem("Couldn't get the update", "Check your internet connection and try again. " + e.Message, FetchAgain);
            return;
        }
        Run.Say("Downloaded version " + Versions.Local);
        shell.ShowVersion();
        await RunSetup(undo, null);
    }

    async Task SetUp(bool undo)
    {
        await WaitForEarlierRun();
        if (!File.Exists(Places.Installer)) { await FetchAndSetUp(undo); return; }
        NewRun();
        Run.Steps.RemoveAt(0);
        await RunSetup(undo, undo ? screens.Undoing : screens.Working);
    }

    static void PutGraphicsBack()
    {
        if (Steam.IsGameRunning || HostedServer.IsRunning) return;
        try { Graphics.Files.PutBack(); }
        catch (Exception e) when (Graphics.IsExpected(e)) { Files.Log("graphics: the own settings couldn't be put back: " + e.Message); }
    }

    async Task RunSetup(bool undo, Action show)
    {
        show?.Invoke();
        if (undo) PutGraphicsBack();
        var end = await Run.Run(undo);
        if (undo) { ShowEndOfUndo(end); return; }
        switch (end)
        {
            case SetupEnd.Done:
                Files.TryWrite(Places.InBase("installed.txt"), Versions.Local);
                CheckedAt = DateTime.Now;
                screens.Ready();
                break;
            case SetupEnd.NotFinished when Run.Need == "steam": screens.SteamNotReady(); break;
            case SetupEnd.NotFinished when Run.Need == "models": screens.ModelsMissing(); break;
            case SetupEnd.NotFinished: screens.StillDownloading(); break;
            case SetupEnd.NoGameFolder: screens.NoGame(); break;
            case SetupEnd.GameIsOpen:
                screens.GameIsOpen();
                CarryOnWhenGameCloses(false);
                break;
            default: screens.Problem("Something went wrong", Run.Failure, Run.Need == "redownload" ? FetchAgain : Repair); break;
        }
    }

    void ShowEndOfUndo(SetupEnd end)
    {
        if (end == SetupEnd.Done)
        {
            Files.TryDelete(Places.InBase("installed.txt"));
            if (!AutoTest.On) Shortcuts.RemoveStartup();
            screens.UndoDone();
        }
        else if (end == SetupEnd.GameIsOpen) { screens.GameIsOpen(); CarryOnWhenGameCloses(true); }
        else screens.Problem("Undo didn't finish", Run.Failure, Undo);
    }

    async void CarryOnWhenGameCloses(bool undo)
    {
        var waitingFor = Run;
        while (Steam.IsGameRunning || HostedServer.IsRunning) await Task.Delay(2000);
        if (Run == waitingFor && !IsWorking) Do(() => SetUp(undo));
    }

    async Task PlayNow(bool join, bool comparesMods = true)
    {
        if (IsHost)
        {
            OldApp.Refresh();
            if (HostTask.IsThere) await HostNow(true);
            else OldApp.Open(shell);
            return;
        }
        if (Steam.IsGameRunning) { screens.GameRunsAlready(); return; }
        screens.Starting(join, StartStage.Checking, 0);
        var newest = await NewestVersion(VersionSecondsBeforePlay);
        if (newest != null && Versions.IsNewer(newest, Versions.Local))
        {
            await Update(newest);
            if (!screens.IsReady) return;
        }
        if (join && comparesMods && await JoinCheck.Look() is { Wrong.Count: > 0 } check) { screens.CantJoinYet(check); return; }
        var address = join && Settings.JoinsByItself ? Invite.Address(Settings.InviteCode) : null;
        var log = new GameLog();
        Files.Log("play: Steam is asked to start the game" + (address == null ? "" : " and to join the server"));
        try { Steam.StartGame(address); }
        catch (System.ComponentModel.Win32Exception e)
        {
            Files.Log("play: Windows couldn't hand that to Steam: " + e.Message);
            screens.Problem("Couldn't ask Steam to start the game", "Start Project Zomboid from Steam instead.", () => Play(join));
            return;
        }
        Settings.PlayedVersion = Versions.Local;
        Follow(log, join);
    }

    async void Follow(GameLog log, bool join, HostStart host = null)
    {
        var (sinceUtc, round) = (DateTime.UtcNow, ++rounds);
        FollowsGame = true;
        try { await FollowUntilItEnds(log, join, host, sinceUtc, () => round == rounds); }
        catch (Exception e) { Files.Log("ending: " + e); }
        if (round != rounds) return;
        FollowsGame = false;
        if (!IsWorking && !shell.IsVisible) shell.CloseForGood();
    }

    async Task FollowUntilItEnds(GameLog log, bool join, HostStart host, DateTime sinceUtc, Func<bool> isNewest)
    {
        screens.Starting(join, StartStage.Opening, 0, host);
        while (!Steam.IsGameRunning)
        {
            if ((DateTime.UtcNow - sinceUtc).TotalSeconds > GameOpensWithinSeconds)
            {
                if (!isNewest() || IsWorking || !screens.IsStarting) return;
                screens.GameDidNotOpen(join);
                shell.ShowInFront();
                return;
            }
            await Task.Delay(1000);
        }
        var opened = DateTime.Now;
        var connections = new DateTime();
        while (Steam.IsGameRunning)
        {
            await Task.Run(log.Read);
            var stage = log.InTheWorld ? StartStage.InTheWorld : log.ModsLoaded >= screens.ModCount ? StartStage.Joining : StartStage.LoadingMods;
            screens.FollowStart(stage, log.ModsLoaded);
            var last = Traces.LastConnectionUtc();
            if (isNewest() && last > sinceUtc && last != connections)
            {
                connections = last;
                await TellHowItGoes(sinceUtc, () => screens.Starting(join, stage, log.ModsLoaded, host));
            }
            await Task.Delay(1500);
        }
        if (isNewest()) await TellHowItEnded(sinceUtc, new EndingTime(DateTime.Now, DateTime.Now - opened));
    }

    async Task TellHowItGoes(DateTime sinceUtc, Action showStart)
    {
        var ending = await Task.Run(() => Ending.Of(Traces.Collect(sinceUtc, Steam.GameFolder, false)));
        if (IsWorking || !screens.IsAboutTheGame) return;
        if (!ending.IsFine) await Tell(ending, new EndingTime(DateTime.Now, null));
        else if (screens.HasEnded) showStart();
    }

    async Task TellHowItEnded(DateTime sinceUtc, EndingTime time)
    {
        var ending = await Task.Run(() => HowItEnded(sinceUtc));
        Files.Log("ending: " + ending);
        Settings.SeenGame = NewestGame.Newest()?.Name ?? Settings.SeenGame;
        if (IsWorking || !screens.IsAboutTheGame) return;
        if (ending.IsFine) { screens.Ready(); return; }
        await Tell(ending, time);
        shell.ShowInFront();
    }

    async Task Tell(Ending ending, EndingTime time)
    {
        var mods = ending.IsAboutMods ? await JoinCheck.Look() : null;
        if (!IsWorking) screens.ItEnded(ending, mods, time);
    }

    static Ending HowItEnded(DateTime sinceUtc)
    {
        for (var look = 1; ; look++)
        {
            var traces = Traces.Collect(sinceUtc, Steam.GameFolder, true);
            if (traces.EndedCleanly || traces.HasRecordOfAStop || look == LooksForWindowsRecord) return Ending.Of(traces);
            Thread.Sleep(SecondsBetweenTries * 1000);
        }
    }

    async Task LookAtLastGame()
    {
        lastGame = null;
        if (Steam.IsGameRunning) return;
        var last = await Task.Run(NewestGame.Newest);
        if (last == null || last.Name == Settings.SeenGame) return;
        var traces = await Task.Run(() => Traces.Collect(last.StartedUtc, Steam.GameFolder, true));
        var ending = traces.Console == "" ? new Ending() : await Task.Run(() => Ending.Of(traces));
        Files.Log($"last game {last.Name}: {ending}");
        if (ending.IsFine) Settings.SeenGame = last.Name;
        else lastGame = (last, ending);
    }

    public string LastGameWords => Demo.On ? Demo.LastGame : lastGame is var (last, ending) ? $"{(ending.IsAStop ? "The game closed by itself" : "Something went wrong in your last game")} {last.When}" : "";

    public async void SeeLastGame()
    {
        if (lastGame is not var (last, ending) || IsWorking) return;
        lastGame = null;
        Settings.SeenGame = last.Name;
        await Tell(ending, new EndingTime(last.Ended, last.Ended - last.StartedUtc.ToLocalTime()));
    }

    public void WorkOnUnseen()
    {
        ShowNotice("Still working", "The setup carries on. We'll tell you when it's done.");
        Files.Log("window closed while the setup works: it carries on unseen");
    }

    async void TellItIsDone()
    {
        ShowNotice(screens.IsReady ? "Ready to play" : "The setup needs you", screens.IsReady ? "Trevor's server is set up on this PC. Click to open RV Friends." : "Click to see what it is waiting for.");
        await Task.Delay(TimeSpan.FromMinutes(15));
        if (!shell.IsVisible && !IsWorking) shell.CloseForGood();
    }

    void ShowNotice(string title, string text)
    {
        if (notice == null)
        {
            notice = Notices.New();
            void Open() { shell.ShowInFront(); notice.Visible = false; }
            notice.BalloonTipClicked += (_, _) => Open();
            notice.Click += (_, _) => Open();
            shell.Closed += (_, _) => notice.Dispose();
        }
        notice.Visible = true;
        notice.Text = "RV Friends: " + title;
        notice.ShowBalloonTip(15000, title, text, ToolTipIcon.None);
    }

    public void AskToUndo() => screens.AskToUndo();
    public void ShowDemo(string name) => screens.ShowDemo(name);

    public async Task RunForTest(string what)
    {
        Settings.GameFolder = what == "bare" || what == "download" ? "" : AutoTest.GameFolder;
        IsWorking = true;
        if (what == "download") await FetchAndSetUp(false, newest: AutoTest.Version);
        else await SetUp(what == "undo");
        IsWorking = false;
    }
}
