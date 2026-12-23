using System.Windows;
using System.Windows.Automation;
using System.Windows.Automation.Peers;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Media;
using System.Windows.Shapes;
using Path = System.Windows.Shapes.Path;

namespace RVFriends.Look;

enum Mark { Ok, No, Look, Dot, DotNow, DotDone }

static class Ui
{
    public static T Coloured<T>(this T element, DependencyProperty property, string key) where T : FrameworkElement
    {
        element.SetResourceReference(property, key);
        return element;
    }

    public static T Named<T>(this T element, string name) where T : UIElement
    {
        AutomationProperties.SetName(element, name);
        return element;
    }

    public static TextBlock Text(string text, double size = 16, string colour = "Ink", bool strong = false) =>
        new TextBlock { Text = text, FontSize = size, FontWeight = strong ? FontWeights.SemiBold : FontWeights.Normal, TextWrapping = TextWrapping.Wrap, LineHeight = size * 1.42, LineStackingStrategy = LineStackingStrategy.BlockLineHeight }
            .Coloured(TextBlock.ForegroundProperty, colour);

    public static TextBlock Soft(string text, double size = 16) => Text(text, size, "Muted");

    public static TextBlock Heading(string text, double size = 29)
    {
        var heading = Text(text, size);
        heading.FontWeight = FontWeights.ExtraBold;
        heading.LineHeight = size * 1.16;
        return heading;
    }

    public static StackPanel Stack(double gap, params UIElement[] children) => Fill(new StackPanel(), new Thickness(0, gap, 0, 0), children);

    static StackPanel Fill(StackPanel panel, Thickness gap, IEnumerable<UIElement> children)
    {
        foreach (var child in children.Where(c => c != null))
        {
            if (panel.Children.Count > 0 && child is FrameworkElement element) element.Margin = new Thickness(gap.Left, gap.Top, element.Margin.Right, element.Margin.Bottom);
            panel.Children.Add(child);
        }
        return panel;
    }

    public static WrapPanel Actions(params UIElement[] children)
    {
        var panel = new WrapPanel { Margin = new Thickness(0, 0, -10, -10) };
        foreach (var child in children.OfType<FrameworkElement>())
        {
            child.Margin = new Thickness(0, 0, 10, 10);
            child.VerticalAlignment = VerticalAlignment.Center;
            panel.Children.Add(child);
        }
        return panel;
    }

    public static UIElement Pair(FrameworkElement left, FrameworkElement right)
    {
        right.Margin = new Thickness(10, 0, 0, 0);
        return new StackPanel { Orientation = Orientation.Horizontal, Children = { left, right } };
    }

    public static Border Card(params UIElement[] children) =>
        new Border { CornerRadius = new CornerRadius(10), BorderThickness = new Thickness(1), Padding = new Thickness(15, 13, 15, 11), Child = Stack(6, children) }
            .Coloured(Border.BackgroundProperty, "Card").Coloured(Border.BorderBrushProperty, "Edge");

    public static Border Card(string title, params UIElement[] children) => Card(new UIElement[] { Heading(title, 17) }.Concat(children).ToArray());

    public static Border Warning(params UIElement[] children)
    {
        var card = Card(children).Coloured(Border.BackgroundProperty, "Warn").Coloured(Border.BorderBrushProperty, Palette.IsContrast ? "Edge" : "Warn");
        foreach (var text in ((StackPanel)card.Child).Children.OfType<TextBlock>()) text.Coloured(TextBlock.ForegroundProperty, "WarnInk");
        return card;
    }

    public static UIElement Point(Mark mark, string text, string more = null, bool strong = false, string colour = "Ink")
    {
        var row = new DockPanel();
        FrameworkElement sign = mark switch
        {
            Mark.Ok => Drawn("M4 13l5 5L20 6", "Green"),
            Mark.No => Drawn("M5 5l14 14M19 5L5 19", "Coral"),
            Mark.Look => Drawn("M12 3l10 18H2zM12 10v5M12 18v.2", "Coral"),
            Mark.DotDone => Dot("Green", "Green"),
            Mark.DotNow => Dot("Coral", "Coral"),
            _ => Dot("Muted", null),
        };
        DockPanel.SetDock(sign, Dock.Left);
        row.Children.Add(sign);
        var words = Text(text, 15, colour, strong);
        row.Children.Add(more == null ? words : Stack(1, words, Soft(more, 14)));
        return row;
    }

    // A row of a list says its state in words, since the coloured dot can't be heard.
    public static UIElement NamedAs(this UIElement row, string name)
    {
        var words = ((Panel)row).Children.OfType<TextBlock>().First();
        AutomationProperties.SetName(words, name);
        return row;
    }

    static Path Drawn(string data, string colour) =>
        new Path { Data = Geometry.Parse(data), Width = 14, Height = 14, Stretch = Stretch.Uniform, StrokeThickness = 2.4, StrokeStartLineCap = PenLineCap.Round, StrokeEndLineCap = PenLineCap.Round, StrokeLineJoin = PenLineJoin.Round, VerticalAlignment = VerticalAlignment.Top, Margin = new Thickness(1, 3, 10, 0) }
            .Coloured(Shape.StrokeProperty, colour);

    static Ellipse Dot(string edge, string fill)
    {
        var dot = new Ellipse { Width = 11, Height = 11, StrokeThickness = 2, VerticalAlignment = VerticalAlignment.Top, Margin = new Thickness(0, 5, 10, 0) }.Coloured(Shape.StrokeProperty, edge);
        return fill == null ? dot : dot.Coloured(Shape.FillProperty, fill);
    }

    static Button Pressable(string style, string text, Action press)
    {
        var button = new Button { Content = text };
        button.SetResourceReference(FrameworkElement.StyleProperty, style);
        button.Click += (_, _) => press();
        return button;
    }

    public static Button Main(string text, Action press) => Pressable("Main", text, press);
    public static Button Plain(string text, Action press) => Pressable("Plain", text, press);
    public static Button Small(string text, Action press) => Pressable("Small", text, press);
    public static Button Link(string text, Action press) => Pressable("Link", text, press);

    public static CheckBox Switch(string name, bool on, Action<bool> changed)
    {
        var box = new CheckBox { IsChecked = on }.Named(name);
        box.SetResourceReference(FrameworkElement.StyleProperty, "Switch");
        box.Checked += (_, _) => changed(true);
        box.Unchecked += (_, _) => changed(false);
        return box;
    }

    public static TextBox Field(string name, string hint, string text = "")
    {
        var field = new TextBox { Text = text, Tag = hint }.Named(name);
        field.SetResourceReference(FrameworkElement.StyleProperty, "Field");
        return field;
    }

    public static WrapPanel Chips(string group, IEnumerable<string> names, string picked, Action<string> pick)
    {
        var chips = new WrapPanel { Margin = new Thickness(0, 0, 0, -8) };
        foreach (var name in names)
        {
            var chip = new RadioButton { Content = name, GroupName = group, IsChecked = name == picked };
            chip.SetResourceReference(FrameworkElement.StyleProperty, "Chip");
            chip.Checked += (_, _) => pick(name);
            chips.Children.Add(chip);
        }
        return chips;
    }

    public static Border Tag(string text) =>
        new Border { CornerRadius = new CornerRadius(6), Padding = new Thickness(8, 4, 8, 1), VerticalAlignment = VerticalAlignment.Top, Child = Text(text, 13, "WarnInk", true) }
            .Coloured(Border.BackgroundProperty, "Warn");

    public static UIElement Sides(UIElement left, UIElement right)
    {
        var row = new Grid();
        row.ColumnDefinitions.Add(new ColumnDefinition());
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        ((FrameworkElement)right).Margin = new Thickness(18, 0, 0, 0);
        ((FrameworkElement)right).VerticalAlignment = VerticalAlignment.Center;
        Grid.SetColumn(right, 1);
        row.Children.Add(left);
        row.Children.Add(right);
        return row;
    }

    public static Columns Columns(int count, params UIElement[] children) => new(count, children);

    public static TextBlock Announced(this TextBlock text)
    {
        AutomationProperties.SetLiveSetting(text, AutomationLiveSetting.Polite);
        return text;
    }

    public static void SayAloud(TextBlock text) => UIElementAutomationPeer.FromElement(text)?.RaiseAutomationEvent(AutomationEvents.LiveRegionChanged);
}

sealed class Columns : Panel
{
    const double Gap = 12, NarrowestColumn = 190;
    readonly int most;

    public Columns(int most, IEnumerable<UIElement> children)
    {
        this.most = most;
        foreach (var child in children.Where(c => c != null)) Children.Add(child);
    }

    int CountFor(double width) => width >= most * NarrowestColumn + (most - 1) * Gap ? most : 1;

    Size Place(double width, bool arrange)
    {
        var count = CountFor(width);
        var each = Math.Max(0, (width - Gap * (count - 1)) / count);
        double top = 0;
        for (var i = 0; i < Children.Count; i += count)
        {
            var row = Children.Cast<UIElement>().Skip(i).Take(count).ToList();
            if (!arrange) row.ForEach(c => c.Measure(new Size(each, double.PositiveInfinity)));
            var height = row.Max(c => c.DesiredSize.Height);
            if (arrange) for (var j = 0; j < row.Count; j++) row[j].Arrange(new Rect(j * (each + Gap), top, each, height));
            top += height + Gap;
        }
        return new Size(width, Math.Max(0, top - Gap));
    }

    protected override Size MeasureOverride(Size available) => Place(double.IsInfinity(available.Width) ? most * NarrowestColumn * 1.5 : available.Width, false);
    protected override Size ArrangeOverride(Size final) { Place(final.Width, true); return final; }
}

// One evening as a strip: loading first, then the time in the world.
sealed class TripBar : StackPanel
{
    public TripBar(int loading, int inWorld, int whole)
    {
        var strip = new Grid { Height = 14, Margin = new Thickness(0, 2, 0, 4) };
        void Part(double share, string colour)
        {
            strip.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(Math.Max(share, whole * 0.03), GridUnitType.Star) });
            var part = new Border { CornerRadius = new CornerRadius(4), BorderThickness = new Thickness(1), Margin = new Thickness(strip.Children.Count == 0 ? 0 : 3, 0, 0, 0) }.Coloured(Border.BackgroundProperty, colour).Coloured(Border.BorderBrushProperty, colour);
            Grid.SetColumn(part, strip.Children.Count);
            strip.Children.Add(part);
        }
        var reached = inWorld > 0;
        Part(reached ? loading : whole, "Coral");
        if (reached) Part(inWorld, "Green");
        Children.Add(strip);
        Children.Add(Ui.Soft(reached ? $"{Hosting.Lasted(loading)} to load, then {Hosting.Lasted(inWorld)} in the world" : $"{Hosting.Lasted(whole)}, and the world was never reached", 15));
    }
}
