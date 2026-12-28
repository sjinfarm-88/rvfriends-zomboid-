using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Threading;

namespace RVFriends.Look;

sealed class CornerSign : Window
{
    const int ExtendedStyle = -20, LetsClicksThrough = 0x20, StaysOffAltTab = 0x80, NeverActive = 0x08000000;
    const uint KeepSize = 0x1, KeepActive = 0x10;
    const double FromLeft = 0.07, FromTop = 0.07;
    static readonly IntPtr OnTop = new(-1);
    static readonly TimeSpan LooksEvery = TimeSpan.FromMilliseconds(300);

    public CornerSign(string title, string text, UIElement last)
    {
        Title = "RV Friends sign";
        WindowStyle = WindowStyle.None;
        AllowsTransparency = true;
        Background = Brushes.Transparent;
        ResizeMode = ResizeMode.NoResize;
        SizeToContent = SizeToContent.WidthAndHeight;
        ShowActivated = ShowInTaskbar = Focusable = IsHitTestVisible = false;
        Topmost = true;
        SetResourceReference(FontFamilyProperty, "Overpass");
        Content = Plate(title, text, last);
    }

    public static Border Plate(string title, string text, UIElement last) =>
        new Border
        {
            CornerRadius = new CornerRadius(12), Padding = new Thickness(3), HorizontalAlignment = HorizontalAlignment.Left, VerticalAlignment = VerticalAlignment.Top,
            Child = new Border { CornerRadius = new CornerRadius(9), BorderThickness = new Thickness(3), Padding = new Thickness(16, 12, 18, 10), MaxWidth = 430, Child = Ui.Stack(4, Ui.Text(title, 20, "SignInk", true).Announced(), Ui.Text(text, 16, "SignInk"), last) }
                .Coloured(Border.BorderBrushProperty, "SignInk"),
        }.Coloured(Border.BackgroundProperty, "Sign");

    public static UIElement Keys(string first, string second, string then)
    {
        var row = new WrapPanel { Margin = new Thickness(0, 4, 0, 0) };
        foreach (var part in new UIElement[] { Key(first), Ui.Text(" + ", 16, "SignInk"), Key(second), Ui.Text(" " + then, 16, "SignInk") }) row.Children.Add(part);
        return row;
    }

    static Border Key(string name) => new Border { CornerRadius = new CornerRadius(4), Padding = new Thickness(7, 2, 7, 0), VerticalAlignment = VerticalAlignment.Top, Child = Ui.Text(name, 14, "Sign", true) }.Coloured(Border.BackgroundProperty, "SignInk");

    public void ShowOver(IntPtr game, TimeSpan time)
    {
        SourceInitialized += (_, _) =>
        {
            var own = new WindowInteropHelper(this).Handle;
            SetWindowLong(own, ExtendedStyle, GetWindowLong(own, ExtendedStyle) | LetsClicksThrough | StaysOffAltTab | NeverActive);
            if (GetWindowRect(game, out var place)) SetWindowPos(own, OnTop, place.Left + (int)((place.Right - place.Left) * FromLeft), place.Top + (int)((place.Bottom - place.Top) * FromTop), 0, 0, KeepSize | KeepActive);
        };
        var frame = new DispatcherFrame();
        var end = new DispatcherTimer { Interval = time };
        var look = new DispatcherTimer { Interval = LooksEvery };
        end.Tick += (_, _) => Close();
        look.Tick += (_, _) => { if (IsAppInFront) Close(); };
        Closed += (_, _) => { end.Stop(); look.Stop(); frame.Continue = false; };
        Show();
        end.Start();
        look.Start();
        Dispatcher.PushFrame(frame);
    }

    public static bool IsAppInFront
    {
        get
        {
            GetWindowThreadProcessId(GetForegroundWindow(), out var id);
            try { using var front = Process.GetProcessById(id); return front.ProcessName == Process.GetCurrentProcess().ProcessName; }
            catch (ArgumentException) { return false; }
        }
    }

    [StructLayout(LayoutKind.Sequential)]
    struct Place { public int Left, Top, Right, Bottom; }

    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr window, out int process);
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr window, int index);
    [DllImport("user32.dll")] static extern int SetWindowLong(IntPtr window, int index, int value);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr window, out Place place);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr window, IntPtr after, int x, int y, int width, int height, uint how);
}
