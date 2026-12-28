using System.Windows;
using System.Windows.Controls;
using System.Windows.Media.Imaging;
using RVFriends.Look;
using RVFriends.Work;

namespace RVFriends;

sealed class GraphicsPage
{
    static readonly (GraphicsLevel Level, string Looks, string Needs)[] Levels =
    {
        (GraphicsLevel.Low, "The plain look. No sun shadows, flat light, small pictures.", "Viewpoint: about 0.5 GB"),
        (GraphicsLevel.Medium, "Sun and shadows, less far away. Medium pictures.", "Viewpoint: about 0.9 GB"),
        (GraphicsLevel.High, "Light beams, soft shade, full-size pictures.", "Viewpoint: about 1.7 GB"),
    };

    readonly Shell shell;
    GraphicsCard card = Demo.On ? new GraphicsCard { Name = "NVIDIA GeForce GTX 1060", Bytes = 6L << 30 } : null;
    GraphicsLevel? now = Demo.On ? GraphicsLevel.High : null;
    bool hasOwn;
    string said = "";

    public GraphicsPage(Shell shell) => this.shell = shell;

    public void Look()
    {
        if (Demo.On) return;
        try { (card, now, hasOwn) = (Graphics.Card(), Graphics.Files.Now(), Graphics.Files.HasOwn); }
        catch (Exception e) when (Graphics.IsExpected(e) || e is System.Security.SecurityException) { Files.Log("graphics: the card or the settings couldn't be read: " + e.Message); }
    }

    public UIElement Build()
    {
        var fits = Graphics.FitFor(card);
        var answer = said == "" ? null : Ui.Soft(said, 15).Announced();
        said = "";
        return Ui.Stack(16,
            Ui.Heading("How should the game look?"),
            Ui.Soft(card == null ? "We couldn't read which graphics card this PC has. Medium is a good start." : card.Words),
            Ui.Columns(3, Levels.Select(l => LevelCard(l, fits)).ToArray()),
            answer,
            Ui.Actions(hasOwn ? Ui.Plain("_Put my own settings back", PutBack) : null, Ui.Plain("Leave it _as it is", () => shell.GoTo(Page.Home))),
            Ui.Soft("Counts from the next start of the game. Your own settings are kept, and one press puts them back. The game's own options can still change everything.", 14));
    }

    UIElement LevelCard((GraphicsLevel Level, string Looks, string Needs) level, GraphicsLevel? fits)
    {
        var name = Ui.Heading($"{level.Level}", 18);
        var isNow = now == level.Level;
        var head = isNow ? Ui.Sides(name, Ui.Tag("Now")) : fits == level.Level ? Ui.Sides(name, Ui.Tag("Fits this PC")) : name;
        var use = isNow ? null : fits == level.Level ? Ui.Main($"Use {level.Level}", () => Use(level.Level)) : Ui.Plain($"Use {level.Level}", () => Use(level.Level));
        var card = Ui.Card(Picture(level.Level), head, isNow && fits == level.Level ? Ui.Soft("Fits this PC", 14) : null, Ui.Text(level.Looks, 15), Ui.Soft(level.Needs, 14));
        return use == null ? card : WithButtonBelow(card, use);
    }

    static Border WithButtonBelow(Border card, FrameworkElement button)
    {
        var words = card.Child;
        card.Child = null;
        DockPanel.SetDock(words, Dock.Top);
        button.VerticalAlignment = VerticalAlignment.Bottom;
        button.Margin = new Thickness(0, 10, 0, 0);
        card.Child = new DockPanel { Children = { words, button } };
        return card;
    }

    static UIElement Picture(GraphicsLevel level)
    {
        var place = System.Reflection.Assembly.GetExecutingAssembly().GetManifestResourceStream($"RVFriends.Pictures.{level}.jpg");
        if (place == null) return null;
        var picture = new Image { Source = BitmapFrame.Create(place, BitmapCreateOptions.None, BitmapCacheOption.OnLoad), Stretch = System.Windows.Media.Stretch.Uniform };
        return picture.Named($"The same street on {level}");
    }

    public GraphicsLevel? OneDown()
    {
        if (Demo.On) return GraphicsLevel.Medium;
        try { return Graphics.Files.OneDown(); }
        catch (Exception e) when (Graphics.IsExpected(e)) { return null; }
    }

    public bool Use(GraphicsLevel level) => Change(files => files.Use(level), $"The game uses {level} from its next start.");
    void PutBack() => Change(files => files.PutBack(), "Your own settings are back.");

    bool Change(Action<GraphicsFiles> change, string done)
    {
        if (Demo.On) return false;
        said = "";
        var works = false;
        if (Steam.IsGameRunning) said = "Quit the game first. It writes its own settings when it closes.";
        else
        {
            try { change(Graphics.Files); (said, works) = (done, true); }
            catch (Exception e) when (Graphics.IsExpected(e)) { said = e.Message; }
            Files.Log("graphics: " + said);
        }
        Look();
        if (shell.Page == Page.Graphics) shell.Open(Page.Graphics);
        return works;
    }
}
