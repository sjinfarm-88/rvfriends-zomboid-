using System.Globalization;
using System.Windows;
using System.Windows.Controls;
using RVFriends.Look;
using RVFriends.Work;

namespace RVFriends;

sealed class WorldPage
{
    const int ShownAtFirst = 8;

    readonly Shell shell;
    bool showsAll;

    public WorldView View;

    public WorldPage(Shell shell) => this.shell = shell;

    public UIElement Build()
    {
        if (View == null) return Ui.Stack(16, Ui.Heading("Your world's trip log"), Ui.Soft("Looking at your world..."));
        var rows = Rows().ToList();
        return Ui.Stack(16,
            Ui.Heading("Your world's trip log"),
            Ui.Soft("Your world is copied before you host, after your game and before an update. Pick a day to go back to it."),
            View.IsInUse ? Ui.Soft("The game is open. Quit it first if you want to go back.") : null,
            rows.Count == 0 ? Ui.Card(Ui.Soft("There is no copy yet. The first one is made when you host.")) : Ui.Card(rows.Take(showsAll ? rows.Count : ShownAtFirst).ToArray()),
            rows.Count > ShownAtFirst ? Ui.Link(showsAll ? "Show less" : $"Show all {rows.Count}", () => { showsAll = !showsAll; Redraw(); }) : null,
            Ui.Soft($"{Count(View.Copies.Count, "copy", "copies")}, {Megabytes(View.Copies.Sum(c => c.Bytes))} of {WorldCopies.MostBytes >> 30} GB. The oldest go first when it's full.", 15));
    }

    IEnumerable<UIElement> Rows()
    {
        var now = View.Now;
        if (now == null && View.SavedAt != null) yield return Ui.Sides(Words(Title(View.SavedAt.Value), "Not copied yet. That happens before you host."), Ui.Tag("Now"));
        foreach (var copy in View.Copies)
        {
            var words = Words(Title(copy.SavedAt), About(copy));
            if (copy != now && (View.IsInUse || !copy.HasWorld)) yield return words;
            else yield return Ui.Sides(words, copy == now ? Ui.Tag("Now") : Ui.Small("Put back", () => shell.Flow.AskToGoBack(copy)).Named("Put back " + Title(copy.SavedAt)));
        }
    }

    static StackPanel Words(string title, string about) => Ui.Stack(0, Ui.Text(title, 16, strong: true), Ui.Soft(about, 15));

    string About(WorldCopy copy) => string.Join(", ", new[] { copy.Why, copy.HasWorld ? "" : "only the players' accounts, no world", View.TripOf(copy) is { } trip ? Hosting.Lasted(trip.WorldSeconds) + " played" : "", Megabytes(copy.Bytes), copy.StaysForever ? "stays for good" : "" }.Where(w => w != ""));

    static string Megabytes(long bytes) => $"{Math.Max(1, bytes >> 20)} MB";
    static string Count(int count, string one, string more) => $"{count} {(count == 1 ? one : more)}";

    static DateTime Today => Demo.On ? DemoHost.LastSave.Date : DateTime.Today;

    public static string Day(DateTime when) => (Today - when.Date).Days switch
    {
        0 => "Today",
        1 => "Yesterday",
        _ => when.ToString(when.Year == Today.Year ? "dddd d MMM" : "d MMM yyyy", CultureInfo.InvariantCulture),
    };

    public static string Title(DateTime when) => $"{Day(when)}, {HostWatch.Clock(when)}";
    public static string InASentence(DateTime when) => InASentence(Title(when));
    public static string InASentence(string title) => title.Replace("Today", "today").Replace("Yesterday", "yesterday");

    public static string WhatLeaves(List<Trip> trips)
    {
        var days = trips.Select(t => Day(t.Started)).Distinct().ToList();
        var names = days.Count switch { 1 => days[0], 2 => $"{days[0]} and {InASentence(days[1])}", _ => $"{days[0]} to {InASentence(days.Last())}" };
        return $"{names}, {Hosting.Lasted(trips.Sum(t => t.WorldSeconds))} of playing";
    }

    public void Redraw()
    {
        if (shell.Page == Page.World) shell.Open(Page.World);
    }
}
