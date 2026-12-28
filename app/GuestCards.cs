using System.Windows;
using System.Windows.Controls;
using RVFriends.Look;
using RVFriends.Work;

namespace RVFriends;

sealed class GuestCards
{
    readonly Action redraw;
    readonly HashSet<string> showsTries = new();
    bool showsInviting;

    public List<Guest> Guests = new();
    public List<MissingInvite> WithoutInvite = new();
    public List<UpdatedMod> Updated = new();

    public GuestCards(Action redraw) => this.redraw = redraw;

    public string Key => string.Join("\n", Guests.Select(g => $"{g.Name} {g.Tries.Count} {g.Last.Stage} {g.Last.Failed} {g.Last.Ended}").Concat(WithoutInvite.Select(m => m.Name)).Concat(Updated.Select(m => m.Key)));

    public void Preview(bool withTries)
    {
        Guests = Work.Guests.Read(DemoHost.Guests, "");
        WithoutInvite = new() { new() { Name = "Kim", PlayedAt = new DateTime(2026, 12, 13, 21, 0, 0) } };
        Updated = HostNews.Read(DemoHost.News).Mods.Take(1).ToList();
        if (withTries) showsTries.Add("Sam");
    }

    public UIElement Build()
    {
        var absent = WithoutInvite.Where(m => Guests.All(g => g.Name != m.Name)).ToList();
        if (Guests.Count == 0 && absent.Count == 0) return null;
        var rows = Guests.Where(g => !g.Last.Failed).OrderBy(g => g.Last.Ended != null).Select(Row);
        return Ui.Stack(10, new[] { Ui.Card("Friends tonight", rows.DefaultIfEmpty(Ui.Soft("Nobody is in yet.", 15)).ToArray()) }
            .Concat(Guests.Where(g => g.Last.Failed).Select(Stuck)).Concat(new[] { absent.Count == 0 ? null : Uninvited(absent) }).ToArray());
    }

    static UIElement Row(Guest guest)
    {
        var last = guest.Last;
        if (last.IsOnTheWay) return Ui.Point(Mark.DotNow, guest.Name, $"loading since {HostWatch.Clock(last.At)}{(guest.Tries.Count > 1 ? $", try {guest.Tries.Count}" : "")}", true);
        return last.Ended == null ? Ui.Point(Mark.Ok, guest.Name, "in the world", true) : Ui.Point(Mark.Dot, guest.Name, $"left at {HostWatch.Clock(last.Ended.Value)}", true);
    }

    UIElement Stuck(Guest guest)
    {
        var answer = Ui.Text("", 14).Announced();
        var isOpen = showsTries.Contains(guest.Name);
        void Copy()
        {
            answer.Text = Screens.TryCopy(MessageFor(guest, Updated)) ? $"Copied. Paste it in a message to {guest.Name}." : "Windows didn't let us copy it. Try again.";
            Ui.SayAloud(answer);
        }
        void Turn()
        {
            if (!showsTries.Remove(guest.Name)) showsTries.Add(guest.Name);
            redraw();
        }
        var tries = guest.FailedInARow == 1 ? "" : $", {guest.FailedInARow} tries";
        return Ui.Warning(
            Ui.Heading($"{guest.Name} couldn't join{tries}, last at {HostWatch.Clock(guest.Last.At)}", 17),
            Ui.Text(Reason(guest, Updated), 15),
            isOpen ? Ui.Text(string.Join("\n", guest.Tries.AsEnumerable().Reverse().Select(t => $"{HostWatch.Clock(t.At)}:  {StoryOf(t)}")), 15) : null,
            Ui.Actions(Ui.Plain($"Copy a message for {guest.Name}", Copy), Ui.Small(isOpen ? "Hide the tries" : "Show the tries", Turn), answer));
    }

    static List<UpdatedMod> UpdatedBefore(JoinTry failed, List<UpdatedMod> updated) => failed.Refusal == "" && failed.Stage is JoinStage.AtTheMods or JoinStage.LoadingMods ? updated.Where(m => m.At <= failed.At).ToList() : new();

    static string Names(List<UpdatedMod> mods) => mods.Count switch { 1 => mods[0].Title, 2 => $"{mods[0].Title} or {mods[1].Title}", _ => $"one of {mods.Count} mods" };

    public static string Reason(Guest guest, List<UpdatedMod> updated)
    {
        var last = guest.Last;
        if (last.Refusal != "") return last.Refusal;
        var likely = UpdatedBefore(last, updated);
        var after = Hosting.Lasted((int)(last.Ended.Value - last.At).TotalSeconds);
        if (likely.Count > 0) return $"{(last.Stage == JoinStage.AtTheMods ? "Stopped at the mods" : $"Left after {after}, before the mods were through")}. Most likely {Names(likely)}: updated {(likely.Count == 1 ? $"at {HostWatch.Clock(likely[0].At)}, " : "")}after you started hosting.";
        return last.Stage switch
        {
            JoinStage.Asking => "The server said no before it looked at the mods. That happens when it is full.",
            JoinStage.AtTheMods => "Stopped at the mods. One is missing or old there. Only their own game knows which one.",
            JoinStage.LoadingMods => $"Left after {after}, while the game was getting or loading the mods. It may have crashed, or they gave up.",
            _ => $"Left after {after}, while the world was loading. It may have crashed, or they gave up.",
        };
    }

    static string StoryOf(JoinTry one)
    {
        if (one.Refusal != "") return "turned away. " + one.Refusal;
        if (one.Ended == null) return one.IsOnTheWay ? "loading" : "in the world";
        var after = Hosting.Lasted((int)(one.Ended.Value - one.At).TotalSeconds);
        return one.Stage switch
        {
            JoinStage.InTheWorld => $"was in, for {after} in all",
            JoinStage.LoadingWorld => $"passed the mods, left while the world was loading, after {after}",
            JoinStage.LoadingMods => $"left before the mods were through, after {after}",
            JoinStage.AtTheMods => $"stopped at the mods, after {after}",
            _ => "turned away at the door",
        };
    }

    public static string MessageFor(Guest guest, List<UpdatedMod> updated)
    {
        var last = guest.Last;
        var help = "Open RV Friends and press Play and join: it gets every mod first. If it stops again, press Copy a note for Trevor there and send it to me.";
        if (last.Refusal.StartsWith("Their game is", StringComparison.Ordinal)) return "Your game is another version than my server. Look in Steam under Downloads, let Project Zomboid update, and try again.";
        if (last.Refusal != "") return $"My server turned you away at {HostWatch.Clock(last.At)}. " + last.Refusal.Replace("Their ", "Your ").Replace("They are", "You are").Replace("They have", "You have").Replace("who they are", "who you are");
        var likely = UpdatedBefore(last, updated);
        if (likely.Count > 0) return $"You can't get in right now because {Names(likely)} was updated after I started my server. I have to host again first, then I'll tell you.";
        return last.Stage switch
        {
            JoinStage.Asking => "My server seems to be full right now. Try again when someone leaves.",
            JoinStage.AtTheMods => "My server stopped you at the mods, so one is missing or old on your PC. " + help,
            _ => $"Your game left my server at {HostWatch.Clock(last.Ended.Value)} while it was still loading. If it crashed, RV Friends says why. {help}",
        };
    }

    UIElement Uninvited(List<MissingInvite> friends)
    {
        void Turn() { showsInviting = !showsInviting; redraw(); }
        var one = friends.Count == 1;
        var names = one ? friends[0].Name : string.Join(", ", friends.Take(3).Select(f => f.Name)) + (friends.Count > 3 ? $" and {friends.Count - 3} more" : "");
        return Ui.Card(
            Ui.Point(Mark.Look, $"{names} {(one ? "isn't" : "aren't")} on your invite list", (one ? $"{names} played here on {friends[0].PlayedAt.ToString("MMMM d", System.Globalization.CultureInfo.InvariantCulture)}. " : "They played here before. ") + "Without an invite the game can turn a friend away and tell you nothing.", true),
            showsInviting ? Ui.Text("In the game, while you host, open the game's menu with Esc and choose Invite Friends. Allow your friend there.", 15) : null,
            Ui.Actions(Ui.Small(showsInviting ? "Hide" : "Show me how to invite", Turn)));
    }

    public static string HowFar(Guest guest) => guest.Last.Refusal != "" ? "turned away" : guest.Last.Stage switch { JoinStage.AtTheMods => "stopped at the mods", JoinStage.LoadingMods => "left before the mods were through", JoinStage.LoadingWorld => "left while the world was loading", _ => "turned away" };
    public static string SignTitle(Guest guest) => $"{guest.Name} can't get in";
    public static string SignText(Guest guest)
    {
        var count = guest.FailedInARow switch { 2 => "Two", 3 => "Three", var more => $"{more}" };
        return $"{count} tries, {HowFar(guest)}. RV Friends has a message you can send.";
    }
}
