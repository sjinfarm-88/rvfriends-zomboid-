using System.Windows;
using RVFriends.Look;
using RVFriends.Work;

namespace RVFriends;

sealed partial class Screens
{
    void ShowWorld()
    {
        Ready();
        shell.GoTo(RVFriends.Page.World);
    }

    public void AskToGoBack(WorldCopy copy, WorldView view)
    {
        var title = $"Go back to {WorldPage.InASentence(copy.SavedAt)}?";
        var gone = view.TripsAfter(copy);
        Show("goback", new Screen
        {
            Title = title,
            Scene = () => new Scene(Mood.Parked, "Go back?", "to " + WorldPage.InASentence(WorldPage.Day(copy.SavedAt))),
            AsksForSomething = true,
            Body = () => Page(title,
                Ui.Card(
                    Ui.Point(Mark.Look, "What came after it leaves the game, for everyone", gone.Count == 0 ? "The world, the characters and what they carry go back together." : WorldPage.WhatLeaves(gone) + ". The world, the characters and what they carry go back together.", true),
                    Ui.Point(Mark.Ok, "The world of now is copied first", "It stays in the list, and that copy is never cleared by itself.", true),
                    Ui.Point(Mark.Ok, "Your mods and server settings don't change", strong: true)),
                Ui.Actions(Ui.Main("_Put it back", () => flow.GoBack(copy)), Ui.Plain("_Keep the world of now", ShowWorld))),
        });
    }

    public void GoingBack(WorldCopy copy) => ShowDriving("goingback", "Putting your world back", "Turning back", "to " + WorldPage.InASentence(WorldPage.Day(copy.SavedAt)), "The world of now is copied first. This takes a few seconds, so leave the game closed.");

    public void WentBack(WorldCopy copy, WorldCopy kept)
    {
        var title = $"Your world is back at {WorldPage.InASentence(copy.SavedAt)}";
        Show("wentback", new Screen
        {
            Title = title,
            Scene = () => new Scene(Mood.Parked, "You're back", WorldPage.Title(copy.SavedAt)),
            AsksForSomething = true,
            Body = () => Page(title,
                Ui.Soft(kept == null ? "Host as always, and everyone is in that world again." : $"Host as always, and everyone is in that world again. Changed your mind? The world from before is in the list as {WorldPage.Title(kept.SavedAt)}."),
                Ui.Actions(Ui.Main("Host no_w", flow.HostAgain), Ui.Plain("_Back to the list", ShowWorld))),
        });
    }

    public void DidNotGoBack(string why) => ShowTrouble("didnotgoback", "Your world is still the same", "Not put back", "Going back didn't work, and nothing was changed. " + why,
        () => new UIElement[] { Ui.Actions(Ui.Main("_Back to the list", ShowWorld)) });
}
