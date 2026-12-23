using System.Windows;
using System.Windows.Automation;
using System.Windows.Automation.Peers;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Shapes;
using Path = System.Windows.Shapes.Path;

namespace RVFriends.Look;

enum Mood { Parked, Driving, Trouble, Inspected }

enum PinSign { Waiting, Fine, Look }

// The drawing is 960 by 320 units: the road stays at the bottom edge and the sky fills whatever height is left.
sealed class Scene : Grid
{
    const double Wide = 960, High = 320, NeededWidth = 800;
    const double ParkedX = 126, ParkedY = 112, DrivingX = 100, DrivingY = 150, UnitsPerPercent = 4.6;

    readonly Canvas drawing = new() { Width = Wide, Height = High, HorizontalAlignment = HorizontalAlignment.Left, VerticalAlignment = VerticalAlignment.Top };
    readonly TranslateTransform coachPlace = new();
    readonly TextBlock signTop, signLow;
    readonly Mood mood;

    public Scene(Mood mood, string top, string low, double percent = 0)
    {
        this.mood = mood;
        ClipToBounds = true;
        MinHeight = 150;
        MaxHeight = 345;
        SetResourceReference(BackgroundProperty, "SkyTop");
        Children.Add(drawing);
        SizeChanged += (_, _) => Fit();

        DrawLand();
        drawing.Children.Add(Sign(out signTop, out signLow));
        var coach = Coach(mood != Mood.Trouble);
        if (mood == Mood.Parked) AddAwning(coach);
        coach.RenderTransform = coachPlace;
        drawing.Children.Add(coach);
        if (mood == Mood.Parked) AddCampfire();
        if (mood == Mood.Trouble) AddTriangle();
        if (mood == Mood.Inspected) coach.Children.Add(Shape("M96 -8L112 6M92 -22A22 22 0 0 0 118 8Z", "#D9D4C2", "#8B9490", 3));
        if (Palette.IsContrast) Visibility = Visibility.Collapsed;
        (coachPlace.X, coachPlace.Y) = Place(percent);
        Say(top, low);
    }

    (double, double) Place(double percent) => mood == Mood.Driving ? (DrivingX + percent * UnitsPerPercent, DrivingY) : (ParkedX, ParkedY);

    public void Update(string top, string low, double percent)
    {
        Say(top, low);
        var x = Place(percent).Item1;
        if (!SystemParameters.ClientAreaAnimation) coachPlace.X = x;
        else coachPlace.BeginAnimation(TranslateTransform.XProperty, new DoubleAnimation(x, TimeSpan.FromSeconds(0.6)));
    }

    void Say(string top, string low)
    {
        (signTop.Text, signLow.Text) = (top, low);
        var what = mood switch { Mood.Driving => "driving down the road", Mood.Trouble => "stopped with a warning triangle", Mood.Inspected => "being checked before it sets off", _ => "parked by a campfire" };
        AutomationProperties.SetName(this, $"{top}, {low}: a motorhome {what}");
    }

    void Fit()
    {
        var scale = Math.Min(ActualHeight / High, ActualWidth / NeededWidth);
        drawing.RenderTransform = new MatrixTransform(scale, 0, 0, scale, (ActualWidth - Wide * scale) / 2, ActualHeight - High * scale);
    }

    static Path Shape(string data, string fill, string stroke = null, double thickness = 0, double opacity = 1)
    {
        var path = new Path { Data = Geometry.Parse(data), StrokeThickness = thickness, Opacity = opacity, StrokeStartLineCap = PenLineCap.Round, StrokeEndLineCap = PenLineCap.Round, StrokeLineJoin = PenLineJoin.Round };
        Paint(path, Path.FillProperty, fill);
        Paint(path, Path.StrokeProperty, stroke);
        return path;
    }

    static void Paint(FrameworkElement shape, DependencyProperty property, string colour)
    {
        if (colour == null) return;
        if (colour.StartsWith("#")) shape.SetValue(property, Palette.Brush(colour));
        else shape.SetResourceReference(property, colour);
    }

    static Path Round(double x, double y, double radius, string fill, double opacity = 1) =>
        Shape(FormattableString.Invariant($"M{x - radius} {y}A{radius} {radius} 0 1 1 {x + radius} {y}A{radius} {radius} 0 1 1 {x - radius} {y}Z"), fill, opacity: opacity);

    static UIElement Box(double x, double y, double width, double height, double corner, string fill, string stroke = null)
    {
        var box = new Rectangle { Width = width, Height = height, RadiusX = corner, RadiusY = corner, StrokeThickness = stroke == null ? 0 : 2 };
        Paint(box, Rectangle.FillProperty, fill);
        Paint(box, Rectangle.StrokeProperty, stroke);
        Canvas.SetLeft(box, x);
        Canvas.SetTop(box, y);
        return box;
    }

    static T At<T>(T shape, Transform transform) where T : UIElement
    {
        shape.RenderTransform = transform;
        return shape;
    }

    void DrawLand()
    {
        var sky = new Rectangle { Width = Wide * 3, Height = 260 };
        Canvas.SetLeft(sky, -Wide);
        var fade = new LinearGradientBrush { StartPoint = new Point(0, 0), EndPoint = new Point(0, 1) };
        foreach (var (key, offset) in new[] { ("SkyTop", 0.0), ("SkyLow", 1.0) })
            fade.GradientStops.Add(new GradientStop(((SolidColorBrush)Application.Current.Resources[key]).Color, offset));
        sky.Fill = fade;
        drawing.Children.Add(sky);
        drawing.Children.Add(Round(470, 150, 44, "Sun"));
        foreach (var (hills, colour) in new[] {
            ("M0 176Q90 120 190 158T400 150T610 162T800 132T960 160V270H0z", "HillFar"),
            ("M0 214Q130 170 270 204T560 196T780 206T960 186V280H0z", "HillNear") })
            foreach (var mirror in new[] { new Matrix(-1, 0, 0, 1, 1, 0), Matrix.Identity, new Matrix(-1, 0, 0, 1, Wide * 2 - 1, 0) })
                drawing.Children.Add(At(Shape(hills, colour), new MatrixTransform(mirror)));
        double[] pines = { -210, -150, 20, 58, 92, 560, 596, 940, 1010, 1090 };
        for (var i = 0; i < pines.Length; i++)
        {
            var size = 0.8 + i % 2 * 0.3;
            drawing.Children.Add(At(Shape("M0-60L15-34H8L21-12H-21L-8-34H-15zM-3-12h6V0h-6z", "Ground"), new MatrixTransform(size, 0, 0, size, pines[i], 226 + i % 3 * 4)));
        }
        drawing.Children.Add(Shape("M-960 224H0Q240 212 480 224T960 220H1920V321H-960z", "Ground"));
        drawing.Children.Add(Shape("M-960 262H1920V310H-960z", "Road"));
        drawing.Children.Add(new Line { X1 = -Wide, X2 = Wide * 2, Y1 = 286, Y2 = 286, StrokeThickness = 4, Stroke = Palette.Brush("#FFD23F"), StrokeDashArray = new DoubleCollection { 8.5, 6.5 } });
    }

    UIElement Sign(out TextBlock top, out TextBlock low)
    {
        var sign = new Canvas { RenderTransform = new TranslateTransform(-62, mood == Mood.Driving ? 0 : 30) };
        sign.Children.Add(Shape(mood == Mood.Driving ? "M690 100V262M870 100V262" : "M690 100V232M870 100V232", null, "#8B9490", 8));
        sign.Children.Add(Box(640, 34, 280, 110, 10, mood == Mood.Trouble ? "#C2411F" : "#0B5A3C"));
        var line = new Rectangle { Width = 268, Height = 98, RadiusX = 7, RadiusY = 7, Stroke = Brushes.White, StrokeThickness = 3 };
        Canvas.SetLeft(line, 646);
        Canvas.SetTop(line, 40);
        sign.Children.Add(line);
        top = new TextBlock { FontSize = 33, FontWeight = FontWeights.ExtraBold, Foreground = Brushes.White };
        low = new TextBlock { FontSize = 22, FontWeight = FontWeights.SemiBold, Foreground = Brushes.White };
        var words = new Viewbox { MaxWidth = 240, Height = 78, Stretch = Stretch.Uniform, StretchDirection = StretchDirection.DownOnly, HorizontalAlignment = HorizontalAlignment.Left, Child = new StackPanel { Children = { top, low } } };
        Canvas.SetLeft(words, 664);
        Canvas.SetTop(words, 54);
        sign.Children.Add(words);
        return sign;
    }

    Canvas Coach(bool lit)
    {
        string glass = "#23444A", window = lit ? "#FFD98A" : glass;
        var coach = new Canvas();
        void Add(params UIElement[] shapes) { foreach (var shape in shapes) coach.Children.Add(shape); }
        Add(Shape("M-10 132A160 7 0 1 1 310 132A160 7 0 1 1 -10 132Z", "#000000", opacity: 0.28),
            Shape("M10 28Q10 12 26 12H262Q284 12 292 34L306 78Q308 84 308 92V112Q308 120 298 120H18Q10 120 10 112z", "#F4F1E6"),
            Shape("M10 84H307Q308 88 308 92V112Q308 120 298 120H18Q10 120 10 112z", "#D9D4C2"),
            Shape("M10 66H200Q232 66 250 84H10z", "#C2411F"),
            Shape("M10 74H190Q220 76 232 84H10z", "#0B6643"),
            Shape("M256 26H266Q277 27 282 40L293 70H256z", glass),
            Shape("M261 30h6l12 36h-8z", "#FFFFFF", opacity: 0.18));
        foreach (var x in new[] { 24, 70, 116 }) Add(Box(x, 28, 36, 27, 4, window), Shape($"M{x + 18} 28v27", null, "#8A7F66", 2));
        Add(Box(172, 26, 34, 86, 4, "#E6E1D0", "#B9B29B"), Box(178, 32, 22, 26, 3, window), Round(199, 76, 2.5, "#6A644F"),
            Box(216, 30, 30, 26, 4, window), Box(60, 4, 40, 9, 3, "#D9D4C2"), Box(130, 6, 26, 7, 3, "#D9D4C2"),
            Box(299, 92, 9, 9, 3, lit ? "#FFF2B8" : "#FF9476"), Box(10, 90, 5, 12, 0, "#C2411F"));
        foreach (var x in new[] { 62, 246 })
            Add(Shape($"M{x - 25} 120a25 25 0 0 1 50 0z", "#2B2F2C"), Round(x, 118, 18, "#171A18"), Round(x, 118, 9, "#B9BEBA"), Round(x, 118, 3, "#555555"));
        return coach;
    }

    static void AddAwning(Canvas coach)
    {
        coach.Children.Add(Shape("M-22 78V134M136 78V134", null, "#8B9490", 3));
        coach.Children.Add(Shape("M28 60L-24 78H138L166 60z", "#C2411F"));
        coach.Children.Add(Shape("M28 60L-24 78H3L50 60zM75 60L45 78H88L108 60zM137 60l-12 18h13l28-18z", "#F4F1E6"));
    }

    void AddCampfire()
    {
        var fire = new Canvas { RenderTransform = new TranslateTransform(506, 252) };
        fire.Children.Add(Round(0, -8, 46, "#FFB35C", 0.22));
        fire.Children.Add(Shape("M-22 0L20-9M22 0L-20-9", null, "#5A3A22", 7));
        fire.Children.Add(Shape("M0-48Q20-26 13-10Q0 2-13-10Q-19-24-6-32Q-6-24 0-24Q5-34 0-48z", "#FF8A3C"));
        fire.Children.Add(Shape("M1-28Q9-17 5-9Q0-4-5-9Q-8-16 1-28z", "#FFE08A"));
        drawing.Children.Add(fire);
    }

    // A numbered round sign at the spot on the motorhome that stands for one group of checks.
    public Scene WithPin(int number, double x, double y, PinSign sign)
    {
        var pin = new Canvas { RenderTransform = new TranslateTransform(ParkedX + x, ParkedY + y) };
        pin.Children.Add(Round(0, 0, 21, "#FFFFFF"));
        pin.Children.Add(Round(0, 0, 17, sign switch { PinSign.Fine => "#0B6643", PinSign.Look => "#C2411F", _ => "#5C6B64" }));
        var digit = new TextBlock { Text = number.ToString(), Width = 34, FontSize = 23, FontWeight = FontWeights.ExtraBold, Foreground = Brushes.White, TextAlignment = TextAlignment.Center };
        Canvas.SetLeft(digit, -17);
        Canvas.SetTop(digit, -14);
        pin.Children.Add(digit);
        drawing.Children.Add(pin);
        return this;
    }

    void AddTriangle() => drawing.Children.Add(At(Shape("M0-52L30 0H-30z", "#FF7A55", "#FFFFFF", 5), new TranslateTransform(480, 254)));

    protected override AutomationPeer OnCreateAutomationPeer() => new PicturePeer(this);

    sealed class PicturePeer : FrameworkElementAutomationPeer
    {
        public PicturePeer(FrameworkElement owner) : base(owner) { }
        protected override AutomationControlType GetAutomationControlTypeCore() => AutomationControlType.Image;
        protected override List<AutomationPeer> GetChildrenCore() => null;
    }
}
