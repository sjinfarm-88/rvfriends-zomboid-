using System.Windows;
using System.Windows.Media;
using Microsoft.Win32;

namespace RVFriends.Look;

static class Palette
{
    public static string Forced = "";

    static readonly Dictionary<string, (string Light, string Dark, string Contrast)> Colours = new()
    {
        ["Back"] = ("#F7FAF8", "#121A16", "#000000"),
        ["Card"] = ("#FFFFFF", "#1A2520", "#000000"),
        ["RailBack"] = ("#E9F1ED", "#0D1411", "#000000"),
        ["Soft"] = ("#DCEBE3", "#1C3128", "#1A1A1A"),
        ["Ink"] = ("#14201A", "#EEF4F0", "#FFFFFF"),
        ["Muted"] = ("#4A5A52", "#A9B8B0", "#FFFFFF"),
        ["Edge"] = ("#CFDAD4", "#2C3A34", "#FFFFFF"),
        ["Green"] = ("#0B6643", "#63D29B", "#FFFF00"),
        ["Coral"] = ("#C2411F", "#FF9476", "#FFFFFF"),
        ["Button"] = ("#0B6643", "#63D29B", "#1AEBFF"),
        ["ButtonInk"] = ("#FFFFFF", "#06180F", "#000000"),
        ["Knob"] = ("#FFFFFF", "#FFFFFF", "#000000"),
        ["Sign"] = ("#0B5A3C", "#0B5A3C", "#1AEBFF"),
        ["SignInk"] = ("#FFFFFF", "#FFFFFF", "#000000"),
        ["Focus"] = ("#0B57D0", "#FFD23F", "#FFFF00"),
        ["Warn"] = ("#FFF0C9", "#3A2F0C", "#000000"),
        ["WarnInk"] = ("#5C4100", "#F7D98A", "#FFFFFF"),
        ["SkyTop"] = ("#7CC4CF", "#0D2A2C", "#000000"),
        ["SkyLow"] = ("#FFE3A8", "#C8593B", "#000000"),
        ["Sun"] = ("#FFF6D6", "#FFD9B0", "#000000"),
        ["HillFar"] = ("#7FAE92", "#1D4A45", "#000000"),
        ["HillNear"] = ("#4D8A69", "#12342F", "#000000"),
        ["Ground"] = ("#3B7550", "#0C231D", "#000000"),
        ["Road"] = ("#4C5653", "#1A2422", "#000000"),
    };

    public static bool IsContrast => Forced == "contrast" || Forced == "" && SystemParameters.HighContrast;

    static bool IsDark => Forced == "dark" || Forced == ""
        && Registry.GetValue(@"HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "AppsUseLightTheme", 1) is 0;

    public static void Load(ResourceDictionary resources)
    {
        resources.MergedDictionaries.Add((ResourceDictionary)Application.LoadComponent(new Uri("/RVFriends;component/look/theme.xaml", UriKind.Relative)));
        Apply(resources);
    }

    public static void Apply(ResourceDictionary resources)
    {
        foreach (var colour in Colours)
        {
            var (light, dark, contrast) = colour.Value;
            resources[colour.Key] = Brush(IsContrast ? contrast : IsDark ? dark : light);
        }
        if (IsContrast && Forced == "") UseWindowsContrastColours(resources);
    }

    static void UseWindowsContrastColours(ResourceDictionary resources)
    {
        foreach (var key in new[] { "Back", "Card", "RailBack", "Soft", "Warn", "Knob" }) resources[key] = SystemColors.WindowBrush;
        foreach (var key in new[] { "Ink", "Muted", "Edge", "WarnInk", "Coral" }) resources[key] = SystemColors.WindowTextBrush;
        foreach (var key in new[] { "Button", "Sign", "Focus" }) resources[key] = SystemColors.HighlightBrush;
        foreach (var key in new[] { "ButtonInk", "SignInk" }) resources[key] = SystemColors.HighlightTextBrush;
        resources["Green"] = SystemColors.HotTrackBrush;
    }

    public static SolidColorBrush Brush(string colour)
    {
        var brush = new SolidColorBrush((Color)ColorConverter.ConvertFromString(colour));
        brush.Freeze();
        return brush;
    }
}
