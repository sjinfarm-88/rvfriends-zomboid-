using System.Windows;
using RVFriends.Look;
using RVFriends.Work;

namespace RVFriends;

// What Home shows on the host PC between pressing Host now and standing in the world.
sealed partial class Screens
{

    static UIElement HostSteps() => Ui.Card("When you see the main menu",
        Ui.Text("1.  Choose Host.", 15),
        Ui.Text("2.  Pick RVFriendsSPMP and start it.", 15),
        Ui.Text("3.  If a small ZombieBuddy window asks about a mod, choose Yes and tick remember first. Your server only loads what you approved.", 15));

    static UIElement HostNotes(HostStart host)
    {
        var good = new List<UIElement>();
        if (host.HelperTrouble != "") good.Add(Ui.Point(Mark.Look, "This game gets no report and no tests", "The helper that runs beside the game couldn't start. The game itself is fine."));
        else
        {
            if (host.GetsReport) good.Add(Ui.Point(Mark.Ok, "This game gets a report", "How it ended, its errors, and whether your server saved."));
            good.AddRange(host.Running.Select(t => Ui.Point(Mark.Ok, "Recording: " + t, "It stops by itself when you quit the game.")));
        }
        good.AddRange(host.LeftOut.Select(t => Ui.Point(Mark.Look, "Left out this time: " + t, "It couldn't be made ready, so the game started without it.")));
        if (host.WorldTrouble != "") good.Add(Ui.Point(Mark.Look, "Your world wasn't copied before this game", host.WorldTrouble));
        if (host.ReaderTrouble != "") good.Add(Ui.Point(Mark.Look, "If the Host screen stops at \"Downloaded X of Y\", press Abort there and host again", "The part that keeps your server from getting stuck there couldn't be used this time."));
        return good.Count == 0 ? null : Ui.Card("With this game", Ui.Columns(2, good.ToArray()));
    }

    public void HostWaitsForSteam(bool openedIt) => Show("hoststeam", new Screen
    {
        Title = openedIt ? "Opening Steam first" : "Waiting for Steam",
        Scene = () => new Scene(Mood.Driving, "One moment", openedIt ? "opening Steam" : "waiting for Steam", 8),
        AsksForSomething = true,
        Taskbar = System.Windows.Shell.TaskbarItemProgressState.Indeterminate,
        Body = () => Page(openedIt ? "Opening Steam first" : "Waiting for Steam",
            Ui.Soft("The game needs Steam. Log in there if it asks. The game starts by itself as soon as Steam is ready."),
            Ui.Actions(Ui.Plain("_Cancel", flow.CancelHosting))),
    });

    public void HostAsksAboutSteam() => ShowTrouble("hoststeamask", "Is Steam ready?", "Is Steam ready?", "We can't tell whether Steam has finished starting. When you see your Library there, press Start the game. A game that starts too early runs without the mods.",
        () => new UIElement[] { Ui.Actions(Ui.Main("S_tart the game", flow.HostAnyway), Ui.Plain("_Cancel", flow.CancelHosting)) });

    public void HostNeedsSteam() => ShowTrouble("hostnosteam", "Open Steam first", "Steam is closed", "We couldn't open it for you. Open Steam and log in. When you see your Library there, press Try again.",
        () => new UIElement[] { Ui.Actions(Ui.Main("_Try again", () => flow.Play(false)), Ui.Plain("_Back", Ready)) });

    public void HostNeedsLoader() => ShowTrouble("hostloader", "The mod loader isn't in the game folder", "Parts are missing", "The mods need ZombieBuddy's two files there (ZombieBuddy.jar and zbNative.dll), and at least one is missing. Repair puts them back.",
        () => new UIElement[] { Ui.Actions(Ui.Main("_Repair", flow.Repair), Ui.Plain("_Back", Ready)) });

    public void HostNeedsGameFolder() => ShowTrouble("hostnogame", "We couldn't find the game folder", "No game found", "In Steam, right-click Project Zomboid, then Manage, then Browse local files. That folder is the one to pick.",
        () => new UIElement[] { Ui.Actions(Ui.Main("_Choose the game folder", () => { if (PickGameFolder(shell)) flow.Play(false); }), Ui.Plain("_Back", Ready)) });

    public void HostAsksAboutTests(List<HostTest> tests)
    {
        var one = tests.Count == 1;
        var title = one ? "Start the new test with the game?" : $"Start the {tests.Count} new tests with the game?";
        Show("hosttests", new Screen
        {
            Title = title,
            Scene = () => new Scene(Mood.Parked, one ? "A new test" : $"{tests.Count} new tests", "yes or no?"),
            AsksForSomething = true,
            Body = () => Page(title,
                Ui.Soft("A test records something while you play, so that a problem can be looked into afterwards. The game starts either way, and you can change your mind on the Hosting page."),
                Ui.Actions(Ui.Main(one ? "_Yes, start it too" : "_Yes, start them too", () => flow.AnswerNewTests(tests, true)), Ui.Plain(one ? "No_t this one" : "No_t these", () => flow.AnswerNewTests(tests, false))),
                Ui.Columns(2, tests.Select(TestCard).ToArray())),
        });
    }

    public void Restarting(bool isSlow)
    {
        var title = isSlow ? "Please quit the game yourself" : "Closing the game";
        Show("hostrestart", new Screen
        {
            Title = title,
            Scene = () => new Scene(Mood.Driving, "Pit stop", isSlow ? "waiting for the game" : "your server saves", 20),
            AsksForSomething = true,
            Taskbar = System.Windows.Shell.TaskbarItemProgressState.Indeterminate,
            Body = () => Page(title,
                Ui.Soft(isSlow ? "It didn't close when we asked. Quit to the desktop from the game's own menu, and the rest goes by itself." : "It closes the same way as when you quit, so your server saves first."),
                Ui.Stack(6,
                    Ui.Point(Mark.DotNow, "The game closes and your server saves", strong: true).NamedAs("The game closes and your server saves, now"),
                    Ui.Point(Mark.Dot, "The mods get their new versions", colour: "Muted").NamedAs("The mods get their new versions, waiting"),
                    Ui.Point(Mark.Dot, "The game opens again, ready for hosting", colour: "Muted").NamedAs("The game opens again, ready for hosting, waiting")),
                Ui.Actions(Ui.Plain("Don't open it a_gain", flow.CancelHosting))),
        });
    }

    public void HostWaitsForServer(bool isSlow)
    {
        var title = isSlow ? "Your server is still running" : "Your server is still saving";
        Show("hostsaves", new Screen
        {
            Title = title,
            Scene = () => new Scene(Mood.Driving, "Pit stop", "your server saves", 20),
            AsksForSomething = true,
            Taskbar = System.Windows.Shell.TaskbarItemProgressState.Indeterminate,
            Body = () => Page(title,
                Ui.Soft(isSlow ? "The game is closed, but its server didn't end. Give it a few more minutes. If this stays, restart the PC and host again: the app doesn't end a server that may still be saving." : "The game is closed, and its server needs a moment longer to save. The rest goes by itself."),
                Ui.Actions(Ui.Plain("Don't host no_w", flow.CancelHosting))),
        });
    }

    public void HostDidNotSee(DateTime? lastSave) => ShowTrouble("hostnosave", "Your server's last save wasn't seen", "Look first", "The mods are up to date, but the server's log doesn't say that it saved when the game closed. " + (lastSave == null ? "No save is in its log at all." : $"The last one in it is from {HostWatch.Clock(lastSave.Value)}.") + " If you host now, the world goes on from there.",
        () => new UIElement[] { Ui.Actions(Ui.Main("Host no_w", flow.HostAgain), Ui.Plain("_Back", Ready)) });

    static UIElement TestCard(HostTest test) => Ui.Card(test.Title,
        Ui.Text(test.What, 15),
        test.ChangesTheGame ? Ui.Point(Mark.Look, "It also changes how the game runs while it is on") : null,
        Ui.Soft("Asked for by: " + test.From, 14));

    void ShowHostDemo(string name)
    {
        var page = shell.Hosting;
        page.Desk = HostDesk.Read(DemoHost.Desk);
        page.Checks = name == "hostlooking" ? null : HostDesk.ReadChecks(name == "hostfine" ? DemoHost.FineChecks : DemoHost.Checks);
        page.GameIsOpen = name is "hostopen" or "hostnews" or "hostguests" or "hosttries";
        if (name is "hostguests" or "hosttries") page.Guests.Preview(name == "hosttries");
        else (page.Guests.Guests, page.Guests.WithoutInvite) = (new(), new());
        page.News = name == "hostnews" ? HostNews.Read(DemoHost.News) : null;
        page.LastSave = DemoHost.LastSave;
        page.ShowAllChecks(name == "hostchecks");
        switch (name)
        {
            case "hoststart": Starting(false, StartStage.LoadingMods, 208, new HostStart { GetsReport = true, Running = { "Java memory log" } }); break;
            case "hosttests": HostAsksAboutTests(page.Desk.Tests.Where(t => t.State == "new").ToList()); break;
            case "hoststeam": HostWaitsForSteam(true); break;
            case "hostrestart": Restarting(false); break;
            case "hostslow": Restarting(true); break;
            case "hostsaves": HostWaitsForServer(false); break;
            case "hoststuck": HostWaitsForServer(true); break;
            case "hostnosave": HostDidNotSee(DemoHost.LastSave); break;
            case "hostsign":
                Ready();
                shell.ShowAlone(CornerSign.Plate(HostWatch.SignTitle(HostNews.Read(DemoHost.News).Mods.Take(1).ToList()), HostWatch.SignText, HostWatch.SignEnd(true)));
                break;
            case "hostguestsign":
                Ready();
                var stuck = Guests.Read(DemoHost.Guests, "").Single(g => g.Name == "Sam");
                shell.ShowAlone(CornerSign.Plate(GuestCards.SignTitle(stuck), GuestCards.SignText(stuck), HostWatch.SignEnd(true)));
                break;
            case "hostloader": HostNeedsLoader(); break;
            case "hostworld" or "hostworldopen":
                Ready();
                shell.World.View = DemoHost.World;
                shell.World.View.IsInUse = name == "hostworldopen";
                shell.Open(RVFriends.Page.World);
                break;
            case "hostgoback": AskToGoBack(DemoHost.World.Copies[4], DemoHost.World); break;
            case "hostgoesback": GoingBack(DemoHost.World.Copies[4]); break;
            case "hostwentback": WentBack(DemoHost.World.Copies[4], DemoHost.World.Copies[0]); break;
            case "hostkeptworld": DidNotGoBack("Drive C:\\ has only 41 MB free."); break;
            default:
                Ready();
                shell.Open(RVFriends.Page.Hosting);
                if (name == "hostmore") shell.ScrollDown();
                break;
        }
    }
}
