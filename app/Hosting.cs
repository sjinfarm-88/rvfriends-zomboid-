using System.Windows;
using System.Windows.Controls;
using RVFriends.Look;
using RVFriends.Work;

namespace RVFriends;

// The Hosting page: a walk around the coach before you set off, and how the last trip went.
sealed class Hosting
{
    static readonly (string Place, string Name, string Fine, double PinX, double PinY)[] Stations =
    {
        ("game", "The game", "Same version as last time", 292, 84),
        ("steam", "Steam downloads", "Nothing waiting, everything here", 106, -2),
        ("mods", "The mod list", "Every mod loads", 142, 98),
        ("ours", "Our own mods and fixes", "They still fit", 62, 118),
    };

    readonly Shell shell;
    bool showsAllChecks, showsWholeGame;

    public HostDesk Desk;
    public DeskChecks Checks;
    public bool GameIsOpen;
    public HostNews News;
    public DateTime? LastSave;

    public readonly GuestCards Guests;

    public Hosting(Shell shell) => (this.shell, Guests) = (shell, new GuestCards(Redraw));

    List<DeskRow> Problems => Checks == null ? new() : Checks.Rows.Where(r => r.NeedsALook).ToList();
    bool HasDesk => Desk?.HasDesk == true;

    string Title => News != null ? News.Mods.Count == 1 ? "A mod updated since you started" : $"{News.Mods.Count} mods updated since you started"
        : GameIsOpen ? "Project Zomboid is open"
        : !HasDesk ? "Host a game"
        : Checks == null ? "Walking around the coach..."
        : Problems.Count == 0 ? Unchecked == 0 ? "Good to go" : Unchecked == Stations.Length ? "Nothing checked yet" : "No problems found"
        : $"Good to go, with {(Problems.Count == 1 ? "one thing" : Problems.Count + " things")} to look at";

    public Scene Scene()
    {
        if (!HasDesk) return null;
        var (top, low) = News != null ? (News.Mods.Count == 1 ? "1 mod updated" : $"{News.Mods.Count} mods updated", "since you started") : GameIsOpen ? ("On the road", "the game is open")
            : Checks == null ? ("One moment", "checking")
            : Problems.Count == 0 ? Unchecked == 0 ? ("Good to go", $"{Checks.Rows.Count} checks are fine") : (Unchecked == Stations.Length ? "Not checked" : "No problems", $"{Stations.Length - Unchecked} of {Stations.Length} stops checked")
            : ($"{Problems.Count} to look at", $"{Checks.Rows.Count - Problems.Count} of {Checks.Rows.Count} are fine");
        var scene = new Scene(Mood.Inspected, top, low);
        for (var i = 0; i < Stations.Length; i++) scene.WithPin(i + 1, Stations[i].PinX, Stations[i].PinY, SignOf(Stations[i].Place));
        return scene;
    }

    int Unchecked => Stations.Count(s => SignOf(s.Place) == PinSign.Waiting);

    PinSign SignOf(string place) => Checks == null ? PinSign.Waiting
        : Problems.Any(p => p.Place == place) ? PinSign.Look
        : Checks.Rows.Any(r => r.Place == place && r.Glyph == Glyph.Ok) ? PinSign.Fine : PinSign.Waiting;

    public UIElement Page() => Ui.Stack(16,
        Ui.Heading(Title).Announced(),
        News != null ? NewsCard() : null,
        News != null ? SaveCard() : null,
        News != null ? null : GameIsOpen
            ? Ui.Soft("If you started it here, it is ready for hosting. If Steam started it, quit the game first and press Host now: otherwise your server runs without the mods' Java parts.")
            : Ui.Actions(Ui.Main("Host no_w", () => shell.Flow.Play(false)), Ui.Soft("Opens the game. Choose Host there, then RVFriendsSPMP.", 15)),
        Guests.Build(),
        HasDesk ? Problem() : null,
        HasDesk && (News == null || Checks != null) ? WalkAround() : null,
        HasDesk || Desk?.HasTests == true ? Ui.Columns(2, HasDesk ? LastGameCard() : null, Desk.HasTests ? TestsCard() : null) : null,
        Ui.Columns(2, InviteCard(), GuestsCard()));

    UIElement NewsCard()
    {
        var mods = string.Join(", ", News.Mods.Select(m => $"{m.Title} at {HostWatch.Clock(m.At)}"));
        var lastStart = Desk?.Last is { WorldSeconds: > 0 } game ? $" Your last start took {Lasted(game.WorldAfterSeconds)}, so tell them first." : " Tell them first.";
        return Ui.Warning(
            Ui.Heading("New friends can't join until you host again", 17),
            Ui.Text(mods + ". The friends who are inside can keep playing.", 15),
            Flow.ClosesTheGame ? null : Ui.Text("When it suits you, quit the game and press Host now here. The mods get their new versions first.", 15),
            Ui.Actions(Flow.ClosesTheGame ? Ui.Main("Save _and restart", shell.Flow.SaveAndRestart) : null, Ui.Plain("Not no_w", shell.Flow.NotNow)),
            Ui.Text("Hosting again disconnects everyone." + lastStart, 15));
    }

    UIElement SaveCard() => LastSave == null ? null : Ui.Card(Ui.Point(Mark.Ok, "Your world was saved at " + HostWatch.Clock(LastSave.Value), "It saves again when you quit.", true));

    UIElement Problem()
    {
        if (Problems.Count == 0) return null;
        var parts = Problems.SelectMany(p => new UIElement[] { Ui.Heading(p.Text, 17), Ui.Text(p.More, 15) }).ToList();
        var said = "Copied. Paste it in a message to Claude.";
        parts.Add(CopyButton("_Copy this for Claude", Checks.CopyText, said));
        return Ui.Warning(parts.ToArray());
    }

    static UIElement CopyButton(string name, string text, string said)
    {
        var answer = Ui.Soft("", 14).Announced();
        var button = Ui.Small(name, () =>
        {
            answer.Text = Screens.TryCopy(text) ? said : "Windows didn't let us copy it. Try again.";
            Ui.SayAloud(answer);
        });
        return Ui.Actions(button, answer);
    }

    UIElement WalkAround()
    {
        var about = Checks == null ? (UIElement)Ui.Soft("This takes a few seconds. You can host already.", 15) : Ui.Pair(
            Ui.Link(showsAllChecks ? "Show less" : $"Show all {Checks.Rows.Count} checks", () => { showsAllChecks = !showsAllChecks; Redraw(); }),
            Ui.Link("Check again", shell.Flow.LoadChecks));
        var head = Ui.Sides(Ui.Heading("Before you set off", 17), about);
        if (showsAllChecks && Checks != null) return Ui.Card(head, Ui.Stack(8, Checks.Rows.Select(RowOf).ToArray()));
        return Ui.Card(head, Ui.Columns(2, Stations.Select(StationRow).ToArray()));
    }

    UIElement StationRow((string Place, string Name, string Fine, double PinX, double PinY) station, int at)
    {
        var name = $"{at + 1}.  {station.Name}";
        if (Checks == null) return Ui.Point(Mark.Dot, name, "Looking...");
        var bad = Problems.FirstOrDefault(p => p.Place == station.Place);
        if (bad != null) return Ui.Point(Mark.Look, name, bad.Text);
        var note = Checks.Rows.FirstOrDefault(r => r.Place == station.Place && r.Glyph == Glyph.Info);
        return SignOf(station.Place) == PinSign.Fine ? Ui.Point(Mark.Ok, name, note?.Text ?? station.Fine) : Ui.Point(Mark.Dot, name, note?.Text ?? "Not checked this time");
    }

    static UIElement RowOf(DeskRow row) => Ui.Point(row.Glyph switch { Glyph.Ok => Mark.Ok, Glyph.Info => Mark.Dot, _ => Mark.Look }, row.Text, row.More == "" ? null : row.More);

    UIElement LastGameCard()
    {
        var game = Desk.Last;
        if (game == null) return Ui.Card("Your last game", Ui.Soft("The next game you start here gets a report when you quit: how it ended, its errors and whether your server saved.", 15));
        var rows = game.Rows.Where(r => showsWholeGame || r.Glyph != Glyph.Info).ToList();
        var parts = new List<UIElement>
        {
            Ui.Sides(Ui.Heading("Your last game", 17), Ui.Soft(When(game.Started), 14)),
            new TripBar(game.WorldAfterSeconds, game.WorldSeconds, game.Seconds),
        };
        parts.AddRange(rows.Select(r => showsWholeGame ? RowOf(r) : Ui.Point(r.NeedsALook ? Mark.Look : Mark.Ok, r.Text)));
        parts.Add(Ui.Actions(
            Ui.Small(showsWholeGame ? "Show less" : "Show e_verything", () => { showsWholeGame = !showsWholeGame; Redraw(); }),
            Ui.Small("Open the lo_gs", () => { if (!Demo.On && Directory.Exists(game.LogsFolder)) Process.Start("explorer.exe", $"\"{game.LogsFolder}\""); })));
        parts.Add(CopyButton("Copy the repo_rt for Claude", game.CopyText, "Copied. Paste it in a message to Claude."));
        return Ui.Card(parts.ToArray());
    }

    static string When(DateTime when) => when == default ? "" : when.ToString("ddd d MMM, h:mm tt", System.Globalization.CultureInfo.InvariantCulture);

    public static string Lasted(int seconds)
    {
        var minutes = (int)Math.Round(seconds / 60.0);
        return minutes < 1 ? $"{seconds} s" : minutes < 60 ? $"{minutes} min" : $"{minutes / 60} h {minutes % 60} min";
    }

    UIElement TestsCard()
    {
        var tests = Desk.Tests.Where(t => t.CanRun).ToList();
        var parts = new List<UIElement> { Ui.Heading("Tests with your next game", 17) };
        if (tests.Count == 0) parts.Add(Ui.Soft("None right now. A test only records, and stops when you quit the game.", 15));
        foreach (var test in tests)
        {
            var words = Ui.Stack(0, Ui.Text(test.Title, 15, strong: true), Ui.Soft(About(test), 14));
            words.ToolTip = test.What;
            parts.Add(Ui.Sides(words, Ui.Switch(test.Title, test.State == "on", on => shell.Flow.AnswerTest(test, on))));
        }
        if (tests.Count > 0) parts.Add(new Border { Margin = new Thickness(0, 6, 0, 0), Child = Ui.Sides(Ui.Soft("Ask me before a new test runs", 14), Ui.Switch("Ask me before a new test runs", Desk.AsksFirst, shell.Flow.AskBeforeTests)) });
        return Ui.Card(parts.ToArray());
    }

    static string About(HostTest test)
    {
        var lastDay = DateTime.TryParse(test.Until, out var day) ? day.ToString("MMMM d", System.Globalization.CultureInfo.InvariantCulture) : test.Until;
        var words = test.State switch
        {
            "stopped" => "Switched off: the game closed right after a start with it.",
            "new" => $"New. Until {lastDay}.",
            _ when test.SessionsToGo > 0 => $"{test.SessionsToGo} more {(test.SessionsToGo == 1 ? "session" : "sessions")}, by {lastDay}.",
            _ => $"Every session until {lastDay}.",
        };
        return test.ChangesTheGame ? words + " Changes how the game runs." : words;
    }

    static UIElement InviteCard()
    {
        var address = Ui.Field("Your address, as friends type it", "Your address, as friends type it", Demo.On || Settings.InviteCode == "" ? "" : Invite.Address(Settings.InviteCode));
        var said = Ui.Soft("The code holds your address, so give it only to friends.", 14).Announced();
        void Copy()
        {
            var code = Invite.Make(address.Text);
            if (code != null && !Demo.On) Settings.InviteCode = code;
            said.Text = code == null ? "That isn't an address like 203.0.113.7 or 203.0.113.7:16261." : Screens.TryCopy(code) ? $"Copied {code}. Send it to a friend." : $"The code is {code}.";
            Ui.SayAloud(said);
        }
        return Ui.Card("Invite code", address, Ui.Actions(Ui.Small("Copy _invite code", Copy)), said);
    }

    static UIElement GuestsCard()
    {
        var invited = Demo.On ? 5 : Regex.Matches(Files.ReadTrimmed(Path.Combine(Places.Zomboid, @"Lua\invited.ini")), @"7656119\d{10}").Count;
        return Ui.Card("Who can join",
            Ui.Point(invited > 0 ? Mark.Ok : Mark.No, invited == 1 ? "1 friend is on the game's invite list" : $"{invited} friends are on the game's invite list"),
            Ui.Soft("The game only lets in people from its own Invite Friends screen.", 14));
    }

    public void ShowAllChecks(bool all) => showsAllChecks = all;

    public void Redraw()
    {
        if (shell.Page == RVFriends.Page.Hosting) shell.Open(RVFriends.Page.Hosting);
    }
}
