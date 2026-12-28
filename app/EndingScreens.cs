using System.Windows;
using System.Windows.Shell;
using RVFriends.Look;
using RVFriends.Work;

namespace RVFriends;

sealed class EndingWords
{
    public string Title, Sign, What, Note, Mod = "", ModMore = "", Sure = "";
    public string[] Steps = { };
}

sealed class EndingTime
{
    readonly string at, played;

    public EndingTime(DateTime at, TimeSpan? played)
    {
        this.at = at.ToString("h:mm tt", System.Globalization.CultureInfo.InvariantCulture);
        var minutes = (int)(played?.TotalMinutes ?? 0);
        this.played = minutes < 1 ? "" : minutes < 60 ? $"{minutes} min" : $"{minutes / 60} h {minutes % 60} min";
    }

    public bool IsOver => played != "";
    public override string ToString() => $"That was at {at}{(IsOver ? $", after {played}" : "")}.";
}

sealed partial class Screens
{
    const string GetsThem = "Quit the game if it is still open, then press the button. It gets every mod first and starts the game after that.";
    const string WasRunning = "Its code was running when it happened. That's a hint, not proof.";
    const string OnHostingPage = "Look at the Hosting page: it shows what your server did last.";
    const string Certain = "How sure: certain. The game wrote this down.";

    public bool HasEnded => shown == "ended";
    public bool IsAboutTheGame => IsReady || IsStarting || HasEnded;

    public void ItEnded(Ending ending, JoinCheck mods, EndingTime time)
    {
        var (words, gameRuns) = (WordsFor(ending, mods, flow.IsHost), !Demo.On && Steam.IsGameRunning);
        Show("ended", new Screen
        {
            Title = words.Title,
            Scene = () => new Scene(Mood.Trouble, "Pulled over", words.Sign),
            AsksForSomething = true,
            Taskbar = TaskbarItemProgressState.Error,
            Body = () =>
            {
                var copied = Ui.Soft("", 14).Announced();
                return Page(words.Title,
                    Ui.Soft($"{words.What} {time}"),
                    ModCard(words, mods),
                    words.Steps.Length == 0 ? null : Ui.Card("What to do", words.Steps.Select((step, i) => (UIElement)Ui.Text(words.Steps.Length == 1 ? step : $"{i + 1}.  {step}", 15)).ToArray()),
                    EndingButtons(ending, NoteFor(ending, words, mods, time), copied, mods?.Wrong.Count == 1 || ending.Mod != "" ? "_Get it and play" : "_Get them and play", gameRuns),
                    Ui.Soft(words.Sure, 14));
            },
        });
    }

    UIElement LastGameCard()
    {
        var words = flow.LastGameWords;
        return words == "" ? null : Ui.Card(Ui.Sides(Ui.Point(Mark.Look, words, null, true), Ui.Small("See _why", flow.SeeLastGame)));
    }

    void ShowEndingDemo(string name)
    {
        var evening = new DateTime(2026, 12, 28, 21, 42, 0);
        var ending = name switch
        {
            "endmod" => new Ending { Kind = EndingKind.ModMissing, Mod = "VP3DBase" },
            "endmemory" => new Ending { Kind = EndingKind.PcMemoryFull },
            "endcrash" => new Ending { Kind = EndingKind.WorldStopped, Mod = "Guns of Marz" },
            "endcharacter" => new Ending { Kind = EndingKind.Character, Said = "Error loading player profile" },
            _ => new Ending { Kind = EndingKind.Unknown },
        };
        var mods = ending.IsAboutMods ? new JoinCheck { Total = 512, Wrong = { Demo.Join.Wrong[0] } } : null;
        ItEnded(ending, mods, new EndingTime(evening, ending.Kind is EndingKind.ModMissing or EndingKind.Character ? null : TimeSpan.FromMinutes(70)));
    }

    static UIElement ModCard(EndingWords words, JoinCheck mods)
    {
        if (mods?.Wrong.Count > 0) return Ui.Card(Group(mods.Missing, "is missing", "are missing", false), Group(mods.Old, "is an old version", "are an old version", false));
        return words.Mod == "" ? null : Ui.Card(Ui.Point(Mark.Look, words.Mod, words.ModMore, true));
    }

    UIElement EndingButtons(Ending ending, string note, System.Windows.Controls.TextBlock copied, string getting, bool gameRuns)
    {
        void Copy()
        {
            copied.Text = TryCopy(note) ? "Copied. Paste it in a message to Trevor." : "Windows didn't let us copy it. Try again.";
            Ui.SayAloud(copied);
        }
        var needsTrevor = ending.Kind == EndingKind.Character && !flow.IsHost;
        var lighter = ending.IsAboutGraphicsLoad && !gameRuns ? shell.Pages.Graphics.OneDown() : null;
        var again = lighter is { } level ? Ui.Main($"Set {level} _and play", () => { if (shell.Pages.Graphics.Use(level)) flow.Play(!flow.IsHost); else shell.Open(RVFriends.Page.Graphics); })
            : ending.IsAboutMods ? Ui.Main(getting, flow.GetThemAndPlay) : gameRuns || needsTrevor ? null : Ui.Main("_Play again", () => flow.Play(!flow.IsHost));
        const string copyIt = "_Copy a note for Trevor";
        var copy = flow.IsHost ? null : needsTrevor ? Ui.Main(copyIt, Copy) : Ui.Plain(copyIt, Copy);
        var report = Ui.Plain(flow.IsHost ? "Make a _report" : "_Report for Trevor", () => { shell.Pages.Describe(note); shell.Open(RVFriends.Page.Help); });
        var same = lighter == null ? null : Ui.Plain("_Play again", () => flow.Play(!flow.IsHost));
        return Ui.Actions(again, same, copy, report, Ui.Small("_Back", Ready), copied);
    }

    public static string NoteFor(Ending ending, EndingWords words, JoinCheck mods, EndingTime time)
    {
        var names = mods == null ? "" : string.Join(", ", mods.Wrong.Select(m => m.Title + (m.IsMissing ? " (missing)" : " (old version)")));
        if (names == "" && ending.Mod != "") names = ending.Mod;
        var facts = new[] { words.Note, ending.Said == "" ? "" : $"It said: \"{ending.Said}\".", names == "" ? "" : $"Mod: {names}.", ending.File == "" ? "" : $"File: {ending.File}.", $"{time}", $"RV Friends {Places.AppVersion}, setup {(Demo.On ? Demo.Version : Versions.Local)}." };
        return Report.WithoutPrivateParts(string.Join(" ", facts.Where(f => f != "")));
    }

    public static EndingWords WordsFor(Ending ending, JoinCheck mods, bool isHost)
    {
        var said = ending.Said == "" ? "" : $" It said: \"{ending.Said.TrimEnd('.')}\".";
        var server = isHost ? "Your server" : "Trevor's server";
        return ending.Kind switch
        {
            EndingKind.ModMissing => new()
            {
                Note = "I can't join: the server has a mod my game doesn't.",
                Title = $"{server} has a mod {(isHost ? "your game doesn't" : "you don't")}", Sign = "Mod missing", What = "The game stopped while it compared the mods.", Sure = Certain,
                Mod = ending.Mod == "" ? "" : ending.Mod + " is missing", ModMore = "That is the mod's short name in the game.", Steps = new[] { GetsThem },
            },
            EndingKind.ModsNotReady => new()
            {
                Note = "I can't join: my game wanted mods from the Workshop first, and that didn't finish.",
                Title = "Some mods weren't up to date", Sign = "Mods not ready", What = "The game wanted to get mods from the Workshop first, and that didn't finish.", Sure = Certain,
                Steps = new[] { GetsThem },
            },
            EndingKind.WorkshopSilent => new()
            {
                Note = "I can't join: Steam's Workshop gave my game no answer.",
                Title = "Steam's Workshop gave no answer", Sign = "No Workshop", What = "The game asked Steam about the mods and got nothing back.", Sure = Certain,
                Steps = new[] { "Look at Steam: it should be open, logged in and online.", "Wait a minute, then try again." },
            },
            EndingKind.Character => new()
            {
                Note = "The server let me in, but my character couldn't be loaded.",
                Title = "Your character couldn't be loaded", Sign = "Character", What = $"{server} let you in, but not your character.{said}", Sure = Certain + " It doesn't say which part of the character is the trouble.",
                Steps = isHost ? new[] { "Think of a mod that was taken off the server lately. A character that uses one of its traits can't be loaded without it.", "Put that mod back, or put back an older copy of your world under Your world." }
                    : new[] { "Send Trevor the note. It can happen when a mod your character used was taken off the server.", "Trying again won't help until Trevor has looked at it." },
            },
            EndingKind.OtherVersion => new()
            {
                Note = "I can't join: my game is another version than the server.",
                Title = "Your game is another version than the server", Sign = "Other version", What = $"The two have to be the same.{said}", Sure = Certain,
                Steps = new[] { "In Steam, look under Downloads if Project Zomboid has an update waiting, and let it finish.", isHost ? "Then start your server again, so both run the new version." : "If there is none, tell Trevor: then it's the server that is behind." },
            },
            EndingKind.TurnedAway => new()
            {
                Note = "I can't join: the server turned me away.",
                Title = $"{server} turned you away", Sign = "Not let in", What = said == "" ? "The game doesn't say why." : said.Trim(), Sure = said == "" ? "How sure: we only know that it said no." : Certain,
                Steps = new[] { "Try once more in a minute.", isHost ? "If it happens again, make a report." : "If it happens again, send Trevor the note." },
            },
            EndingKind.GameGaveUp => new()
            {
                Note = "I can't join: my game ended the try itself.",
                Title = "The game stopped the try to join", Sign = "Not joined", What = "It ended the connection by itself. Its own message in the game says why.", Sure = "How sure: certain that your game ended it. It didn't write down the reason.",
                Steps = new[] { "Read the message in the game.", isHost ? "Try once more. If it happens again, make a report." : "Try once more. If it happens again, send Trevor the note and that message." },
            },
            EndingKind.NoAnswer => new()
            {
                Note = "I can't join: the server doesn't answer my game.",
                Title = $"{server} didn't answer", Sign = "No answer", What = "Your game knocked and nobody opened.", Sure = "How sure: certain that no answer came. Why, this PC can't see.",
                Steps = isHost ? new[] { OnHostingPage } : new[] { "Ask Trevor if the server is up.", "If it is, check your invite code under Settings. The address can change." },
            },
            EndingKind.ServerClosed => new()
            {
                Note = "I can't join: the server ended the connection before I was in.",
                Title = "The server closed the door while you were joining", Sign = "Server closed", What = "It ended the connection before you were in.", Sure = "How sure: certain that the server ended it. Why, this PC can't see.",
                Steps = isHost ? new[] { OnHostingPage } : new[] { "Ask Trevor if the server was stopped or started again.", "Then try again." },
            },
            EndingKind.ConnectionLost => new()
            {
                Note = "My connection to the server broke.",
                Title = "The connection to the server broke", Sign = "Connection lost", What = "Nothing came from the server any more.", Sure = "How sure: certain that it broke. Which side it was, this PC can't see.",
                Steps = new[] { "Ask the others. If they fell out too, it was the server.", "If it was only you, look at your internet. A cable is steadier than Wi-Fi." },
            },
            EndingKind.WorldStopped => new()
            {
                Note = "My game hit an error and left the world.",
                Title = "The game hit an error and left the world", Sign = "World stopped", What = "The game itself went on, back in the menu.",
                Mod = ending.Mod, ModMore = WasRunning, Sure = ending.Mod == "" ? "How sure: certain about the error. None of the mods' own code was in it, so we can't name one." : "How sure: certain about the error, likely about the mod.",
                Steps = new[] { "Play again. Most of these don't come back.", "If it does, make the report, so it can be mended." },
            },
            EndingKind.PcMemoryFull => new()
            {
                Note = "My game closed: my PC ran out of memory.",
                Title = "Your PC ran out of memory", Sign = "Memory full", What = "All programs together had used it up, and the game was the one that asked last.", Sure = Certain + " No mod is named, because it's about the sum of everything.",
                Steps = new[] { "Close your browser and other big programs.", "Play again. If it keeps happening, restart the PC first." },
            },
            EndingKind.GameMemoryFull => new()
            {
                Note = "My game closed: it ran out of its own memory.",
                Title = "The game ran out of its own memory", Sign = "Memory full", What = "It may only use a set amount, and that was full.", Sure = Certain,
                Steps = new[] { "Play again. A fresh start empties it.", "If it happens again, make the report. The amount can be raised." },
            },
            EndingKind.GraphicsDriver => new()
            {
                Note = "My game closed: my graphics driver stopped.",
                Title = "Your graphics driver stopped", Sign = "Driver stopped", What = $"The crash was in {ending.File}, which belongs to the graphics card's driver.", Sure = "How sure: certain about the file. A mod can still have asked the driver for something it couldn't do.",
                Steps = new[] { "Restart the PC.", "Get the newest driver from NVIDIA, AMD or Intel, whichever made your card.", "If it happens again, make the report." },
            },
            EndingKind.NoView => new()
            {
                Note = "Viewpoint's 3D view switched itself off on my PC.",
                Title = "Viewpoint couldn't draw the 3D view", Sign = "No 3D view", What = "It switched itself off after an error.", Mod = "Viewpoint", ModMore = "Often another mod that changes Viewpoint is behind it, after one of the two was updated.", Sure = "How sure: certain that it was Viewpoint. What made it stop is in the report.",
                Steps = new[] { "Play again. The app looks for newer fixes first.", "If the view is still flat, make the report." },
            },
            EndingKind.Froze => new()
            {
                Note = "My game stopped answering.",
                Title = "The game stopped answering", Sign = "Frozen", What = "Windows noted that it hung, and then it was closed.", Sure = "How sure: certain that it hung. Why, nobody wrote down.",
                Steps = new[] { "Loading can look just like that for many minutes, so give it time.", "If it froze while you played, make the report." },
            },
            EndingKind.Crashed => new()
            {
                Note = "My game crashed.",
                Title = "The game crashed", Sign = "Crashed", What = ending.File == "" ? "It stopped in the middle of its work." : $"It stopped inside {ending.File}.",
                Mod = ending.Mod, ModMore = WasRunning, Sure = ending.Mod == "" ? "How sure: certain that it crashed. No mod's code was seen in it." : "How sure: certain that it crashed, likely about the mod.",
                Steps = new[] { "Play again.", "If it happens again, make the report." },
            },
            _ => new()
            {
                Note = "My game closed by itself, and nothing on my PC says why.",
                Title = "The game closed by itself", Sign = "Closed", What = "Nothing on this PC says why.", Sure = "How sure: we don't know this one. If you ended it in Task Manager yourself, that was it.",
                Steps = new[] { "Play again.", "If it happens again, make the report." },
            },
        };
    }
}
