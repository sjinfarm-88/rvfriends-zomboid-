using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using RVFriends.Look;
using RVFriends.Work;

namespace RVFriends;

// The pages beside Home.
sealed class Pages
{
    static readonly string[] Reasons = { "Game won't start", "Can't join", "It froze", "Something looks wrong", "Other" };

    readonly Shell shell;
    string section = "All", openMod = Demo.On ? "RVFRadial" : "", reason = Reasons[0], note = "";

    public Pages(Shell shell) => this.shell = shell;

    public static List<Change> Changes => Versions.ReadChanges(Demo.On ? Demo.ChangeNotes : Files.ReadTrimmed(Places.InSetup("CHANGES.txt")));

    public string TitleOf(Page page) => page switch { Page.Mods => "Our own mods", Page.News => "What's new", Page.Help => "Report a problem", Page.Settings => "Settings", _ => "Host a game" };

    public UIElement Build(Page page) => page switch { Page.Mods => ModsPage(), Page.News => NewsPage(), Page.Help => HelpPage(), Page.Settings => SettingsPage(), _ => HostingPage() };

    static List<OwnMod> ReadMods()
    {
        if (!Demo.On) return ModList.Read(Places.Setup, Changes);
        var mods = ModList.FromList(Demo.Mods);
        foreach (var mod in mods) mod.History = Changes.Where(c => c.Title.Contains(mod.Name)).ToList();
        return mods;
    }

    UIElement ModsPage()
    {
        var mods = ReadMods();
        if (mods.Count == 0) return Ui.Stack(16, Ui.Heading("Our own mods"), Ui.Soft("They show up here once Trevor's server is set up on this PC."));
        var search = Ui.Field("Search our mods", "Search our mods");
        var list = new Border { CornerRadius = new CornerRadius(10), BorderThickness = new Thickness(1) }.Coloured(Border.BackgroundProperty, "Card").Coloured(Border.BorderBrushProperty, "Edge");
        void Fill()
        {
            bool Fits(OwnMod mod) => (section == "All" || mod.Section == section) && $"{mod.Name} {mod.What}".IndexOf(search.Text.Trim(), StringComparison.OrdinalIgnoreCase) >= 0;
            var rows = mods.Where(Fits).Select(ModRow).ToList();
            list.Child = rows.Count == 0 ? new Border { Padding = new Thickness(15), Child = Ui.Soft("No mod of ours matches that.") } : Rows(rows);
        }
        search.TextChanged += (_, _) => Fill();
        Fill();
        var sections = mods.Select(m => m.Section).Where(s => s != "").Distinct().ToList();
        var chips = sections.Count == 0 ? null : Ui.Chips("sections", new[] { "All" }.Concat(sections), section, picked => { section = picked; Fill(); });
        return Ui.Stack(16, Ui.Heading("Our own mods"), search, chips, list);
    }

    static StackPanel Rows(IEnumerable<UIElement> rows)
    {
        var panel = new StackPanel();
        foreach (var row in rows)
            panel.Children.Add(new Border { BorderThickness = new Thickness(0, panel.Children.Count == 0 ? 0 : 1, 0, 0), Child = row }.Coloured(Border.BorderBrushProperty, "Edge"));
        return panel;
    }

    UIElement ModRow(OwnMod mod)
    {
        var history = Ui.Stack(6, mod.History.Count == 0 ? new[] { (UIElement)Ui.Soft("No changes in the recent notes.", 15) } : mod.History.Select(c => (UIElement)Ui.Stack(0, Ui.Text(c.Version, 14, "Muted", true), Ui.Text(c.Title, 15))).ToArray());
        history.Margin = new Thickness(15, 0, 15, 12);
        var row = new ToggleButton
        {
            IsChecked = openMod == mod.Id,
            Content = Ui.Sides(Ui.Stack(0, Ui.Text(mod.Name, 16, strong: true), Ui.Soft(mod.What, 15)), Ui.Soft(mod.Version, 15)),
        }.Named($"{mod.Name} {mod.Version}: {mod.What}");
        row.SetResourceReference(FrameworkElement.StyleProperty, "ListRow");
        void Follow()
        {
            history.Visibility = row.IsChecked == true ? Visibility.Visible : Visibility.Collapsed;
            AutomationProperties.SetItemStatus(row, row.IsChecked == true ? "Changes shown below" : "Press to see its changes");
        }
        row.Click += (_, _) => { openMod = row.IsChecked == true ? mod.Id : ""; Follow(); };
        Follow();
        return new StackPanel { Children = { row, history } };
    }

    UIElement NewsPage()
    {
        var changes = Changes.Take(25).ToList();
        if (changes.Count == 0) return Ui.Stack(16, Ui.Heading("What's new"), Ui.Soft("Changes show up here once Trevor's server is set up on this PC."));
        return Ui.Stack(14, new UIElement[] { Ui.Heading("What's new") }.Concat(changes.Select(change =>
        {
            var title = Ui.Heading(change.Title, 18);
            var head = change.NeededToJoin ? Ui.Sides(title, Ui.Tag("Needed to join")) : title;
            return Ui.Card(new[] { head, Ui.Soft(change.Version, 14) }.Concat(change.Notes.Select(n => Ui.Point(Mark.Ok, n))).ToArray());
        })).ToArray());
    }

    UIElement HelpPage()
    {
        var words = Ui.Field("What were you doing when it happened?", "What were you doing when it happened?", note);
        words.AcceptsReturn = true;
        words.TextWrapping = TextWrapping.Wrap;
        words.MinHeight = 78;
        words.VerticalContentAlignment = VerticalAlignment.Top;
        words.TextChanged += (_, _) => note = words.Text;
        var said = Ui.Soft("Then send it to Trevor any way you like", 15).Announced();
        async void Make()
        {
            if (Demo.On) return;
            said.Text = "Gathering the logs...";
            try
            {
                var desktop = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
                var file = await Task.Run(() => Report.Make(reason, note, desktop));
                said.Text = $"Saved to your desktop as {Path.GetFileName(file)}. Send it to Trevor.";
                Process.Start("explorer.exe", $"/select,\"{file}\"");
            }
            catch (Exception e)
            {
                Files.Log("report: " + e);
                said.Text = "It couldn't be saved: " + e.Message;
            }
            Ui.SayAloud(said);
        }
        return Ui.Stack(16, Ui.Heading("What went wrong?"),
            Ui.Chips("reasons", Reasons, reason, picked => reason = picked),
            words,
            Ui.Columns(2,
                Ui.Card("What goes in the file", Ui.Point(Mark.Ok, "The game's logs from your last session"), Ui.Point(Mark.Ok, "What this app did"), Ui.Point(Mark.Ok, "Your mod list and versions"), Ui.Point(Mark.Ok, "Windows version, memory, graphics card")),
                Ui.Card("What stays out", Ui.Point(Mark.No, "Passwords and the server address"), Ui.Point(Mark.No, "Your Windows user name"), Ui.Point(Mark.No, "Anything outside the game"))),
            Ui.Actions(Ui.Main("Make the _file", Make), said));
    }

    static UIElement Setting(string name, UIElement about, UIElement control) => new Border { Padding = new Thickness(15, 12, 15, 10), Child = Ui.Sides(Ui.Stack(0, Ui.Text(name, 16, strong: true), about), control) };

    UIElement SettingsPage()
    {
        bool tells = Demo.On || Shortcuts.TellsAboutUpdates, opens = !Demo.On && Shortcuts.OpensWithWindows;
        void SaveStartup() { if (!Demo.On) Shortcuts.SetStartup(tells, opens); }

        var code = Ui.Field("Invite code from Trevor", "RVF-0000-0000", Demo.On ? Demo.InviteCode : Settings.InviteCode);
        code.Width = 200;
        code.HorizontalAlignment = HorizontalAlignment.Left;
        code.Margin = new Thickness(0, 6, 0, 2);
        var codeAnswer = Ui.Soft("The address it holds stays on this PC.", 15).Announced();
        var folder = Ui.Soft(Demo.On ? @"D:\SteamLibrary\steamapps\common\ProjectZomboid" : Steam.GameFolder ?? "Not found yet", 15);

        var rows = new List<UIElement>
        {
            Setting("Tell me when there is an update", Ui.Soft("One small Windows notice after you sign in", 15), Ui.Switch("Tell me when there is an update", tells, on => { tells = on; SaveStartup(); })),
            Setting("Open with Windows", Ui.Soft("Off means the app only opens when you open it", 15), Ui.Switch("Open with Windows", opens, on => { opens = on; SaveStartup(); })),
            Setting("Invite code", new StackPanel { Children = { code, codeAnswer } }, Ui.Small("Sa_ve", () => { if (!Demo.On) Screens.SaveCode(code, codeAnswer); })),
            Setting("Join by itself (being tested)", Ui.Soft("Play and join sends the game straight to the server. Off until a friend has tried it for real.", 15), Ui.Switch("Join by itself, being tested", Settings.JoinsByItself, on => Settings.JoinsByItself = on)),
            Setting("Game folder", folder, Ui.Small("_Change", () => { if (Screens.PickGameFolder(shell)) folder.Text = Settings.GameFolder; })),
            Setting("Text size", Ui.Soft("Ctrl and plus or minus work too", 15), Ui.Actions(Ui.Small("Smaller", () => shell.Zoom(-0.1)), Ui.Small("Bigger", () => shell.Zoom(0.1)))),
            Setting("Repair", Ui.Soft("Checks every file we added and puts back what is missing. Your saves are not touched.", 15), Ui.Small("Re_pair", () => GoHomeAnd(shell.Flow.Repair))),
            Setting("Undo the setup", Ui.Soft("Puts back every file we changed. Steam mods stay subscribed.", 15), Ui.Small("_Undo", () => { if (!shell.Flow.IsWorking) shell.Flow.AskToUndo(); })),
        };
        var list = new Border { CornerRadius = new CornerRadius(10), BorderThickness = new Thickness(1), Child = Rows(rows) }.Coloured(Border.BackgroundProperty, "Card").Coloured(Border.BorderBrushProperty, "Edge");
        return Ui.Stack(16, Ui.Heading("Settings"), list, Ui.Soft("RV Friends app " + Places.AppVersion, 14));
    }

    void GoHomeAnd(Action act)
    {
        shell.Open(Page.Home);
        act();
    }

    UIElement HostingPage()
    {
        var address = Ui.Field("Your address, as friends type it", "Your address, as friends type it", Demo.On || Settings.InviteCode == "" ? "" : Invite.Address(Settings.InviteCode));
        var said = Ui.Soft("The code holds your address, so give it only to friends.", 15).Announced();
        void Copy()
        {
            var code = Invite.Make(address.Text);
            if (code != null && !Demo.On) Settings.InviteCode = code;
            said.Text = code == null ? "That isn't an address like 203.0.113.7 or 203.0.113.7:16261." : Screens.TryCopy(code) ? $"Copied {code}. Send it to a friend." : $"The code is {code}.";
            Ui.SayAloud(said);
        }
        var invited = Demo.On ? 5 : InvitedCount();
        return Ui.Stack(16, Ui.Heading("Host a game"),
            Ui.Actions(Ui.Main("Host no_w", () => shell.Flow.Play(false)), Ui.Soft("Opens your hosting tools: the checks, the tests and your last game's report.", 15)),
            Ui.Columns(2,
                Ui.Card("Invite code", address, Ui.Small("_Copy invite code", Copy), said),
                Ui.Card("Who can join", Ui.Point(invited > 0 ? Mark.Ok : Mark.No, invited == 1 ? "1 friend is on the game's invite list" : $"{invited} friends are on the game's invite list"), Ui.Soft("The game only lets in people from its own Invite Friends screen.", 15))));
    }

    static int InvitedCount() => Regex.Matches(Files.ReadTrimmed(Path.Combine(Places.Zomboid, @"Lua\invited.ini")), @"7656119\d{10}").Count;
}
