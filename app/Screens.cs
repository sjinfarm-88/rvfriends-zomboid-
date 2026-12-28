using System.Windows;
using System.Windows.Controls;
using System.Windows.Shell;
using RVFriends.Look;
using RVFriends.Work;

namespace RVFriends;

enum StartStage { Checking, Opening, LoadingMods, Joining, InTheWorld }

// Everything the Home page can show.
sealed partial class Screens
{
    readonly Flow flow;
    readonly Shell shell;
    string shown = "";
    StartStage stage;
    int modsLoaded;
    bool hosting;

    public Screens(Flow flow, Shell shell) => (this.flow, this.shell) = (flow, shell);

    public bool IsReady => shown == "ready";
    public bool IsStarting => shown == "start";

    public int ModCount
    {
        get
        {
            if (Demo.On) return 570;
            if (flow.Run.Facts.TryGetValue("mods", out var said) && int.TryParse(said, out var count)) return count;
            return Files.ReadTrimmed(Places.InSetup(@"installer\playset-mods.txt")).Split(new[] { ';' }, StringSplitOptions.RemoveEmptyEntries).Length;
        }
    }

    void Show(string name, Screen screen)
    {
        shown = name;
        shell.Show(screen);
    }

    static UIElement Page(string title, params UIElement[] parts) => Ui.Stack(16, new UIElement[] { Ui.Heading(title) }.Concat(parts).ToArray());

    void ShowTrouble(string name, string title, string sign, string text, params UIElement[] parts) => ShowTrouble(name, title, sign, text, () => parts);

    void ShowTrouble(string name, string title, string sign, string text, Func<UIElement[]> parts) => Show(name, new Screen
    {
        Title = title,
        Scene = () => new Scene(Mood.Trouble, "Pulled over", sign),
        AsksForSomething = true,
        Taskbar = TaskbarItemProgressState.Paused,
        Body = () => Page(title, new UIElement[] { Ui.Soft(text) }.Concat(parts()).Concat(new[] { NotesCard("What we know") }).Where(p => p != null).ToArray()),
    });

    UIElement NotesCard(string title) => flow.Run.Notes.Count == 0 ? null : Ui.Warning(new UIElement[] { Ui.Heading(title, 17) }.Concat(flow.Run.Notes.Select(n => Ui.Text(n, 15))).ToArray());

    Button ReportButton() => Ui.Plain("_Report a problem", () => shell.Open(RVFriends.Page.Help));

    public void Checking() => ShowDriving("checking", "Checking for updates", "Checking", "for updates", "Looking at Trevor's page for anything new. This takes a few seconds.");
    public void UpdatingApp(string version) => ShowDriving("app", "Getting a newer app", "Updating", "RV Friends " + version, "This window closes for a moment and comes back by itself.");
    public void FinishingUp() => ShowDriving("wait", "Finishing up from last time", "One moment", "still working", "The setup from before is still finishing. This carries on by itself.");
    public void Undoing() => ShowDriving("undo", "Putting everything back", "Turning back", "restoring files", "The files the setup changed come back from its backups.");

    void ShowDriving(string name, string title, string signTop, string signLow, string text) => Show(name, new Screen
    {
        Title = title,
        Scene = () => new Scene(Mood.Driving, signTop, signLow, 30),
        Taskbar = TaskbarItemProgressState.Indeterminate,
        Body = () => Page(title, Ui.Soft(text)),
    });

    public void Welcome()
    {
        var code = Ui.Field("Invite code from Trevor", "RVF-0000-0000", Demo.On ? Demo.InviteCode : Settings.InviteCode);
        var approve = new CheckBox { Content = Ui.Text("Approve the server's mods for me, so ZombieBuddy doesn't ask about each one", 15), IsChecked = !Files.ReadTrimmed(Places.InBase("approve-java.txt")).StartsWith("n", StringComparison.OrdinalIgnoreCase) }.Named("Approve the server's mods for me");
        approve.SetResourceReference(FrameworkElement.StyleProperty, "Tick");
        Show("welcome", new Screen
        {
            Title = "Welcome",
            Scene = () => new Scene(Mood.Parked, "Welcome", "Trevor's server"),
            Body = () =>
            {
                Loose(code);
                Loose(approve);
                var answer = CodeAnswer(code);
                void Install()
                {
                    if (code.Text.Trim() != "" && !SaveCode(code, answer)) { code.Focus(); return; }
                    flow.Install(approve.IsChecked == true);
                }
                return Page("Set up Trevor's server",
                    Ui.Actions(Ui.Main("_Install", Install), Ui.Soft($"About {Places.ModsGb} GB of mods, through Steam")),
                    approve,
                    Ui.Columns(2,
                        Ui.Card("Your PC", PcChecks().ToArray()),
                        Ui.Card("Got an invite code?", code, answer)));
            },
        });
    }

    static void Loose(FrameworkElement element) => (element.Parent as Panel)?.Children.Remove(element);

    static TextBlock CodeAnswer(TextBox code)
    {
        var answer = Ui.Soft("It keeps the server's address on this PC, ready for joining.", 15).Announced();
        code.TextChanged += (_, _) => { if (Invite.Address(code.Text) != null) answer.Text = "That code is good."; };
        return answer;
    }

    public static bool SaveCode(TextBox code, TextBlock answer)
    {
        var good = Invite.Address(code.Text) != null;
        if (good) Settings.InviteCode = code.Text.Trim().ToUpperInvariant();
        answer.Text = good ? "Saved on this PC." : "That code has a typo in it. Check it against Trevor's message.";
        Ui.SayAloud(answer);
        return good;
    }

    static IEnumerable<UIElement> PcChecks()
    {
        var steam = Demo.On ? SteamState.Ready : Steam.State;
        yield return steam switch
        {
            SteamState.Ready => Ui.Point(Mark.Ok, "Steam is open and logged in"),
            SteamState.Missing => Ui.Point(Mark.No, "Steam wasn't found", "Install Steam and log in first."),
            SteamState.Closed => Ui.Point(Mark.No, "Steam is closed", "Open it and log in."),
            _ => Ui.Point(Mark.No, "Steam isn't logged in yet"),
        };
        var game = Demo.On ? @"D:\SteamLibrary\steamapps\common\ProjectZomboid" : Steam.GameFolder;
        if (game == null) { yield return Ui.Point(Mark.No, "Project Zomboid wasn't found yet", "Install it in Steam first. If it is installed, we'll ask where it is."); yield break; }
        yield return Demo.On || !Steam.IsGameRunning ? Ui.Point(Mark.Ok, "Project Zomboid is installed") : Ui.Point(Mark.No, "Project Zomboid is open", "Close it before you press Install.");
        var free = Demo.On ? 412 : FreeGb(game);
        if (free >= 0) yield return free >= Places.ModsGb + 8 ? Ui.Point(Mark.Ok, $"{free} GB free") : Ui.Point(Mark.No, $"Only {free} GB free", $"The mods need about {Places.ModsGb} GB.");
    }

    static long FreeGb(string folder)
    {
        try { return new DriveInfo(Path.GetPathRoot(folder)).AvailableFreeSpace >> 30; }
        catch (Exception e) when (e is IOException or ArgumentException or UnauthorizedAccessException) { return -1; }
    }

    (string Top, string Low, string Title) WorkingWords()
    {
        var run = flow.Run;
        if (run.Current == null) return ("Setting off", "getting ready", "Getting ready");
        if (run.WaitsForModels) return ("Our own mods", "3D models", run.ModelWords);
        if (run.WaitsForMods) return ($"{Math.Max(0, run.ModsDone)} of {run.ModsTotal}", "mods downloaded", "Downloading the mods");
        if (run.Current.Key == "get" && run.DownloadWords != "") return ("Downloading", "only what changed", run.DownloadWords);
        return ($"Step {run.Steps.IndexOf(run.Current) + 1} of {run.Steps.Count}", run.Current.Title.ToLowerInvariant(), run.Current.Title);
    }

    // The words that move while the setup runs are changed in place, so the keyboard and a screen reader stay where they are.
    void ShowWorking(string name, Func<string> title, string text, bool withSteps, params UIElement[] more)
    {
        var screen = new Screen { Title = title() ?? "Setting things up", Taskbar = TaskbarItemProgressState.Indeterminate };
        screen.Scene = () => { var words = WorkingWords(); return new Scene(Mood.Driving, words.Top, words.Low, flow.Run.Percent); };
        screen.Body = () =>
        {
            var heading = Ui.Heading(title() ?? WorkingWords().Title).Announced();
            var bar = new ProgressBar { Maximum = 100, Value = flow.Run.Percent }.Named("Setup");
            var steps = new Border();
            var later = Ui.Small("_Finish later", () => { SetupRun.StopWaiting(); });
            later.HorizontalAlignment = HorizontalAlignment.Left;
            later.Click += (_, _) => later.IsEnabled = false;
            screen.Refresh = () =>
            {
                var words = WorkingWords();
                var was = heading.Text;
                heading.Text = title() ?? words.Title;
                if (heading.Text != was) Ui.SayAloud(heading);
                bar.Value = flow.Run.Percent;
                shell.Scene?.Update(words.Top, words.Low, flow.Run.Percent);
                later.Visibility = flow.Run.WaitsForMods || flow.Run.WaitsForModels ? Visibility.Visible : Visibility.Collapsed;
                if (withSteps) steps.Child = Ui.Columns(2, flow.Run.Steps.Select(StepRow).ToArray());
            };
            screen.Refresh();
            foreach (var part in more) if (part is FrameworkElement { Parent: Panel panel }) panel.Children.Remove(part);
            return Ui.Stack(16, new UIElement[] { heading, bar, Ui.Soft(text), withSteps ? steps : null }.Concat(more).Concat(new[] { later }).ToArray());
        };
        Show(name, screen);
    }

    static UIElement StepRow(SetupStep step) => step.State switch
    {
        StepState.Done => Ui.Point(Mark.DotDone, step.Title).NamedAs(step.Title + ", done"),
        StepState.Now => Ui.Point(Mark.DotNow, step.Title, strong: true).NamedAs(step.Title + ", in progress"),
        _ => Ui.Point(Mark.Dot, step.Title, colour: "Muted").NamedAs(step.Title + ", waiting"),
    };

    public void Working()
    {
        var first = Demo.On || Versions.SetUp == "";
        ShowWorking("working", () => null, first
            ? "You can close this window or use your PC. The download goes on, and we'll tell you when it's done."
            : "Making sure your mods and fixes are in place. This usually takes under a minute.", true);
    }

    public void Updating(string version, List<Change> news)
    {
        var needed = news.Any(c => c.NeededToJoin);
        var list = news.Count == 0 ? null : Ui.Card("What's changing", news.Take(4).Select(c => Ui.Point(Mark.Ok, c.Title)).ToArray());
        ShowWorking("updating", () => flow.Run.Current?.Key == "get" && flow.Run.DownloadWords != "" ? flow.Run.DownloadWords : "Getting Trevor's changes", needed ? "You need this one to join. It installs by itself." : "It installs by itself.", false, list);
    }

    public void Ready() => Show("ready", new Screen
    {
        Title = "Ready to play",
        Scene = () => new Scene(Mood.Parked, "Ready to play", $"{ModCount} mods up to date"),
        Body = () => Page("Everything's ready", PlayButtons(), LastGameCard(), NotesCard("Good to know"), ReadyFacts()),
    });

    UIElement PlayButtons()
    {
        if (flow.IsHost) return Ui.Actions(Ui.Main("_Play or host", () => flow.Play(false)), Ui.Plain("_Checks and last game", () => shell.GoTo(RVFriends.Page.Hosting)));
        return Ui.Actions(Ui.Main("_Play and join", () => flow.Play(true)), Ui.Plain("_Just open the game", () => flow.Play(false)));
    }

    UIElement ReadyFacts()
    {
        var hasCode = Demo.On || Settings.InviteCode != "";
        var news = Pages.Changes.Where(c => Demo.On || Versions.IsNewer(c.Version, Settings.PlayedVersion)).ToList();
        var version = Demo.On ? Demo.Version : Versions.Local;
        return Ui.Columns(3,
            Ui.Card(Ui.Text(Places.ServerName, 17, strong: true), hasCode ? Ui.Soft("Address saved on this PC", 15) : Ui.Link("Add your invite code", () => shell.Open(RVFriends.Page.Settings))),
            Ui.Card(Ui.Text(version, 17, strong: true), Ui.Soft("Checked " + Ago(flow.CheckedAt), 15)),
            Ui.Card(Ui.Text(Settings.PlayedVersion == "" && !Demo.On ? "Newest change" : "New since you played", 17, strong: true), Ui.Soft(news.Count > 0 ? news[0].Title : "Nothing new", 15), Ui.Link("See all", () => shell.Open(RVFriends.Page.News))));
    }

    static string Ago(DateTime when)
    {
        if (Demo.On) return "a moment ago";
        if (when == default) return "earlier";
        var minutes = (int)(DateTime.Now - when).TotalMinutes;
        return minutes < 2 ? "a moment ago" : minutes < 60 ? $"{minutes} minutes ago" : "at " + when.ToString("HH:mm");
    }

    public void Starting(bool join, StartStage now, int loaded, HostStart host = null)
    {
        (stage, modsLoaded, hosting) = (now, loaded, host != null);
        var screen = new Screen { Title = "Starting the game", AsksForSomething = hosting };
        screen.Scene = () => new Scene(Mood.Driving, "On the way", hosting ? "ready for hosting" : "to Trevor's server", StagePercent);
        var whileLoading = hosting ? "The game can look frozen while it loads, so give it time. Your server loads the mods' Java parts too, because you started the game here."
            : "Trevor's own PC took about 14 minutes from connecting to standing in the world. The game can look frozen while it loads, so give it time.";
        var inTheWorld = host?.GetsReport == true ? "You can close this window. When you quit the game, its report is on the Hosting page." : "You can close this window. If the game stops by itself, it comes back and tells you why.";
        screen.Body = () =>
        {
            var heading = Ui.Heading(StageTitle).Announced();
            var steps = new Border();
            var about = Ui.Soft("");
            var stuck = Ui.Small("It's st_uck", () => shell.Open(RVFriends.Page.Help));
            screen.Refresh = () =>
            {
                about.Text = stage == StartStage.InTheWorld ? inTheWorld : whileLoading;
                stuck.Visibility = stage == StartStage.InTheWorld ? Visibility.Collapsed : Visibility.Visible;
                if (heading.Text != StageTitle) { heading.Text = StageTitle; Ui.SayAloud(heading); }
                steps.Child = Ui.Stack(6, StageRows().ToArray());
                shell.Scene?.Update("On the way", hosting ? "ready for hosting" : "to Trevor's server", StagePercent);
            };
            screen.Refresh();
            return Ui.Stack(16, heading, about,
                hosting ? Ui.Columns(2, steps, HostSteps()) : join ? Ui.Columns(2, steps, JoinSteps()) : steps,
                hosting ? HostNotes(host) : null,
                Ui.Actions(stuck, Ui.Small("_Back", Ready)));
        };
        Show("start", screen);
    }

    double StagePercent => stage switch { StartStage.Checking => 5, StartStage.Opening => 15, StartStage.LoadingMods => 20 + 40.0 * Math.Min(1, modsLoaded / (double)Math.Max(1, ModCount)), StartStage.Joining => 72, _ => 86 };
    string StageTitle => stage == StartStage.InTheWorld ? "You're in. Have fun!" : hosting ? "Starting the game, ready for hosting" : "Joining takes a while the first time";

    IEnumerable<UIElement> StageRows()
    {
        var loading = stage == StartStage.LoadingMods && modsLoaded > 0 ? $"Loading mods: {Math.Min(modsLoaded, ModCount)} of {ModCount}" : $"Loading {ModCount} mods";
        string[] names = { hosting ? "Checking for changes and copying your world" : "Checking for changes", "Opening the game", loading, hosting ? "Main menu, then your server and the world" : "Main menu, then the server and the world", "In the world" };
        return names.Select((name, i) => i < (int)stage || stage == StartStage.InTheWorld
            ? Ui.Point(Mark.DotDone, name).NamedAs(name + ", done")
            : i == (int)stage ? Ui.Point(Mark.DotNow, name, strong: true).NamedAs(name + ", now") : Ui.Point(Mark.Dot, name, colour: "Muted").NamedAs(name + ", waiting"));
    }

    static UIElement JoinSteps()
    {
        var address = Demo.On ? "203.0.113.7:16261" : Invite.Address(Settings.InviteCode);
        if (Settings.JoinsByItself && address != null) return Ui.Card("Joining", Ui.Text("The game heads for the server by itself. If it stops at the main menu, choose Join there.", 15));
        var copied = Ui.Soft("", 14).Announced();
        var copy = address == null ? null : Ui.Small("_Copy the address", () => copied.Text = TryCopy(address.Split(':')[0]) ? "Copied. Port: " + address.Split(':')[1] : "Windows didn't let us copy it. Try again.");
        return Ui.Card("When you see the main menu",
            Ui.Text("1.  Choose Join.", 15),
            Ui.Text("2.  First time: fill in the server's address, a user name and a password you'll remember, then Save and Join. Leave the server password empty.", 15),
            Ui.Text($"3.  After that: Favorites, {Places.ServerName}, Join.", 15),
            copy, copy == null ? null : copied);
    }

    public static bool TryCopy(string text)
    {
        try { Clipboard.SetText(text); return true; }
        catch (System.Runtime.InteropServices.COMException) { return false; }
    }

    public void FollowStart(StartStage now, int loaded)
    {
        if (!IsStarting || (stage, modsLoaded) == (now, loaded)) return;
        (stage, modsLoaded) = (now, loaded);
        shell.Refresh(StagePercent);
    }

    const int NamesInALine = 3;

    public void CantJoinYet(JoinCheck check)
    {
        var showsAll = false;
        const string title = "You can't join yet";
        void Draw() => Show("cantjoin", new Screen
        {
            Title = title,
            Scene = () => new Scene(Mood.Trouble, $"{check.Wrong.Count} to fix", $"{check.Total - check.Wrong.Count} of {check.Total} mods are ready"),
            AsksForSomething = true,
            Taskbar = TaskbarItemProgressState.Paused,
            Body = () => Page(title,
                Ui.Soft("Trevor's server only lets you in with the same mods and versions. One button gets what is missing."),
                Ui.Card(Group(check.Missing, "is missing", "are missing", showsAll), Group(check.Old, "is an old version", "are an old version", showsAll)),
                Ui.Actions(Ui.Main("_Get them and play", flow.GetThemAndPlay), Ui.Plain(showsAll ? "Show l_ess" : "Show _all", () => { showsAll = !showsAll; Draw(); }), Ui.Plain("Play an_yway", flow.PlayAnyway))),
        });
        Draw();
    }

    static UIElement Group(List<WrongMod> mods, string one, string more, bool showsAll)
    {
        if (mods.Count == 0) return null;
        var megabytes = mods.Sum(m => m.Bytes) / 1048576.0;
        var title = (mods.Count == 1 ? "1 mod " + one : $"{mods.Count} mods {more}") + (megabytes < 1 ? "" : $", {megabytes:0} MB");
        var shown = showsAll || mods.Count <= NamesInALine + 1 ? mods.Count : NamesInALine;
        var names = mods.Take(shown).Select(m => m.Title + (m.IsMissing || m.Updated == default ? "" : $" (updated {Day(m.Updated)})"));
        return Ui.Point(Mark.No, title, string.Join(showsAll ? "\n" : ", ", names) + (shown < mods.Count ? $" and {mods.Count - shown} more" : ""), true);
    }

    static string Day(DateTime when)
    {
        var days = ((Demo.On ? new DateTime(2026, 12, 28) : DateTime.Today) - when.Date).Days;
        return days <= 0 ? "today" : days == 1 ? "yesterday" : "on " + when.ToString("MMMM d", System.Globalization.CultureInfo.InvariantCulture);
    }

    public void GameRunsAlready() => ShowTrouble("running", "Project Zomboid is already open", "The game is open", "Close it first if you want to start it from here.", Ui.Actions(Ui.Main("_Back", Ready)));

    public void GameDidNotOpen(bool join) => ShowTrouble("noopen", "The game didn't open", "The game didn't open", "Steam was asked three minutes ago. Look at Steam: it may be updating the game or asking something.",
        () => new UIElement[] { Ui.Actions(Ui.Main("_Try again", () => flow.Play(join)), ReportButton()) });

    public void SteamNotReady()
    {
        var run = flow.Run;
        var here = run.ModsTotal > 0 && run.ModsDone > 0 ? $"{run.ModsDone} of {run.ModsTotal} mods are here. " : "The mods come through Steam. ";
        ShowTrouble("steam", "Steam isn't ready yet", "Steam isn't ready", here + "Open Steam and log in. When you see your Library there, press Keep going.",
            () => new UIElement[] { Ui.Actions(Ui.Main("Keep _going", flow.Repair), ReportButton()) });
    }

    public void StillDownloading()
    {
        var run = flow.Run;
        var count = run.ModsTotal > 0 && run.ModsDone >= 0 ? $"{run.ModsDone} of {run.ModsTotal} mods are here so far. " : "";
        ShowTrouble("later", "Steam is still downloading", "Not finished yet", count + "Leave Steam open so it can finish. You can watch it there under Downloads. Then press Keep going: it only does what's left.",
            () => new UIElement[] { Ui.Actions(Ui.Main("Keep _going", flow.Repair), ReportButton()) });
    }

    public void ModelsMissing() => ShowTrouble("modelsleft", "Some 3D models are missing", "Not finished yet", "Some of our own 3D models haven't arrived, so those things can be invisible in the game. Press Keep going to get the rest. What came is kept.",
        () => new UIElement[] { Ui.Actions(Ui.Main("Keep _going", flow.Repair), Ui.Plain("_Play anyway", () => flow.Play(!flow.IsHost)), ReportButton()) });

    public void NoGame() => ShowTrouble("nogame", "We couldn't find Project Zomboid", "No game found", "If it isn't installed yet, install it in Steam and press Try again. If it is, show us its folder: in Steam, right-click Project Zomboid, then Manage, then Browse local files.",
        () => new UIElement[] { Ui.Actions(Ui.Main("_Choose the game folder", () => { if (PickGameFolder(shell)) flow.Repair(); }), Ui.Plain("_Try again", flow.Repair)) });

    public static bool PickGameFolder(Window owner)
    {
        using var picker = new System.Windows.Forms.FolderBrowserDialog { Description = "Pick the Project Zomboid folder, the one that contains ProjectZomboid64.exe", ShowNewFolderButton = false };
        if (Demo.On || picker.ShowDialog() != System.Windows.Forms.DialogResult.OK) return false;
        if (Steam.IsGameFolder(picker.SelectedPath)) { Settings.GameFolder = picker.SelectedPath; return true; }
        MessageBox.Show(owner, "That folder doesn't contain ProjectZomboid64.exe, so it isn't the game folder.\n\nIn Steam: right-click Project Zomboid, then Manage, then Browse local files. The folder that opens is the right one.", "RV Friends", MessageBoxButton.OK, MessageBoxImage.Warning);
        return false;
    }

    public void GameIsOpen() => ShowTrouble("open", "Close Project Zomboid first", "The game is open", "Its files can't be changed while it runs. This carries on by itself as soon as the game is closed.");

    public void Offline(bool isSetUp)
    {
        if (!isSetUp)
        {
            ShowTrouble("nointernet", "No internet connection", "No connection", "The setup has to come from Trevor's page first, and we can't reach it.", () => new UIElement[] { Ui.Actions(Ui.Main("_Try again", flow.Check)) });
            return;
        }
        ShowTrouble("offline", "Couldn't check for updates", "No connection", "You can still play with what you have. If Trevor changed the server since, you may not get in until you're back online.",
            () => new UIElement[] { PlayButtons(), Ui.Actions(Ui.Small("_Try again", flow.Check)) });
    }

    public void Problem(string title, string what, Action retry) => ShowTrouble("problem", title, "Something's wrong", what,
        () => new UIElement[] { Ui.Actions(Ui.Main("_Try again", retry), ReportButton()), Ui.Soft("The steps that finished stay done, so trying again is safe.", 15) });

    public void AskToUndo() => ShowTrouble("askundo", "Undo the setup", "Undo?", "This puts back every file the setup changed. You can't join Trevor's server until you set it up again. Your saves and your Steam mods stay.",
        () => new UIElement[] { Ui.Actions(Ui.Main("_Undo the setup", flow.Undo), Ui.Plain("_Keep it", flow.Check)) });

    public void UndoDone() => Show("undone", new Screen
    {
        Title = "Everything was put back",
        Scene = () => new Scene(Mood.Parked, "All done", "back as it was"),
        AsksForSomething = true,
        Body = () => Page("Everything was put back",
            Ui.Soft("The game is how it was before RV Friends. The mods are still in your Steam subscriptions; unsubscribe there if you don't want them."),
            NotesCard("What we know"),
            Ui.Actions(Ui.Main("_Close", shell.CloseForGood), Ui.Plain("Set it _up again", Welcome))),
    });

    public void ShowDemo(string name)
    {
        var run = flow.Run;
        run.Notes.Clear();
        Demo.IsHost = name.StartsWith("host");
        Demo.LastGame = name == "readylast" ? "The game closed by itself last night at 11:52 PM" : "";
        switch (name)
        {
            case "hosthome": Ready(); break;
            case "welcome": Welcome(); break;
            case "install":
                run.Enter("mods");
                (run.ModsDone, run.ModsTotal) = (247, 486);
                Working();
                break;
            case "models":
                run.Enter("mods");
                (run.ModsDone, run.ModsTotal) = (486, 486);
                run.ReadLine("FACT|models|214000000|741000000|Getting 706.7 MB of models");
                Working();
                break;
            case "modelsleft":
                run.Notes.Add("The connection broke before all models of RVFGuns had arrived. What came is kept, and Keep going gets the rest.");
                ModelsMissing();
                break;
            case "update":
                run.Enter("fixes");
                Updating(Demo.Version, Pages.Changes);
                break;
            case "ready" or "readylast": Ready(); break;
            case "readynotes":
                run.Notes.Add("Viewpoint - Interface: the author has updated this mod since our fix was made, so the fix was skipped. Tell Trevor.");
                Ready();
                break;
            case "cantjoin": CantJoinYet(Demo.Join); break;
            case { } ending when ending.StartsWith("end"): ShowEndingDemo(ending); break;
            case "start": Starting(true, StartStage.LoadingMods, 312); break;
            case "inworld": Starting(false, StartStage.InTheWorld, 570); break;
            case "checking": Checking(); break;
            case "steam":
                (run.ModsDone, run.ModsTotal) = (291, 486);
                SteamNotReady();
                break;
            case "later":
                (run.ModsDone, run.ModsTotal) = (291, 486);
                StillDownloading();
                break;
            case "nogame": NoGame(); break;
            case "gameopen": GameIsOpen(); break;
            case "noopen": GameDidNotOpen(true); break;
            case "offline": Offline(true); break;
            case "nointernet": Offline(false); break;
            case "problem": Problem("Something went wrong", "A game file is missing (ProjectZomboid64.json). In Steam, right-click Project Zomboid, then Properties, Installed Files, Verify.", Ready); break;
            case "askundo": AskToUndo(); break;
            case "undone": UndoDone(); break;
            case { } host when host.StartsWith("host"): ShowHostDemo(host); break;
            default:
                Ready();
                shell.Open((Page)Enum.Parse(typeof(Page), name, true));
                break;
        }
    }
}
