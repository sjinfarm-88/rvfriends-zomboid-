using System.Web.Script.Serialization;
using Microsoft.Win32;

namespace RVFriends.Work;

enum GraphicsLevel { Low, Medium, High }

sealed class GraphicsCard
{
    public string Name = "";
    public long Bytes;

    public bool IsBuiltIn => Regex.IsMatch(Name, @"(?i)\bIntel\b(?!.*\bArc\b)|Radeon(\(TM\))? (Graphics|Vega|\d{3}M\b)");
    public string Words => Name + (IsBuiltIn ? ", built into the processor" : $", {Math.Round(Bytes / 1073741824.0)} GB");
}

sealed class GraphicsFiles
{
    // Forced by Viewpoint: its "Potato", "Low" and "Default" are called Low, Medium and High on its own screen.
    static readonly string[] Presets = { "Potato", "Low", "Default" };
    const string SetByHand = "Custom";
    static readonly string[] PresetKeys = { "graphics.preset", "packPreset.default" };
    static readonly (string Key, string Mark)[] Sizes = { ("maxTextureSize", ".rvfriends-model-textures"), ("maxVehicleTextureSize", ".rvfriends-vehicle-textures") };
    // Forced by the game: options.ini counts texture sizes 1 to 4 for 256, 512, 1024 and 2048 pixels.
    const int SmallestSize = 2;
    static readonly Encoding EveryByteStays = Encoding.GetEncoding(28591);

    readonly string viewpoint, options, own;

    public GraphicsFiles(string zomboid, string noteOfOwn) => (viewpoint, options, own) = (Path.Combine(zomboid, "viewpoint-live.properties"), Path.Combine(zomboid, "options.ini"), noteOfOwn);

    public bool HasOwn => File.Exists(own);
    public bool GameHasOptions => File.Exists(options);

    static string Read(string file) => File.Exists(file) ? File.ReadAllText(file, EveryByteStays) : "";
    static string PatternOf(string key) => $@"(?m)^{Regex.Escape(key)}=([^\r\n]*)";
    static string ValueOf(string text, string key) => Regex.Match(text, PatternOf(key)) is { Success: true } line ? line.Groups[1].Value.Trim() : null;

    static string With(string text, string key, string value)
    {
        if (value == null) return Regex.Replace(text, PatternOf(key) + @"\r?\n?", "");
        if (ValueOf(text, key) != null) return Regex.Replace(text, PatternOf(key), $"{key}={value}");
        var end = text.Contains("\r\n") || text == "" ? "\r\n" : "\n";
        return text + (text == "" || text.EndsWith("\n") ? "" : end) + $"{key}={value}{end}";
    }

    public GraphicsLevel? Now()
    {
        var (presets, sizes) = (Read(viewpoint), Read(options));
        foreach (GraphicsLevel level in Enum.GetValues(typeof(GraphicsLevel)))
            if (PresetKeys.All(k => (ValueOf(presets, k) ?? "Default") == Presets[(int)level]) && Sizes.All(s => ValueOf(sizes, s.Key) == SizeOf(level))) return level;
        return null;
    }

    static string SizeOf(GraphicsLevel level) => $"{SmallestSize + (int)level}";

    public void Use(GraphicsLevel level)
    {
        if (!GameHasOptions) throw new IOException("The game hasn't saved its options yet. Start it once, quit it, and pick again.");
        if (!HasOwn) KeepOwn();
        Write(PresetKeys.ToDictionary(k => k, _ => Presets[(int)level]), Sizes.ToDictionary(s => s.Key, _ => SizeOf(level)));
    }

    void KeepOwn()
    {
        var (presets, sizes) = (Read(viewpoint), Read(options));
        var kept = PresetKeys.ToDictionary(k => k, k => ValueOf(presets, k)).Concat(Sizes.ToDictionary(s => s.Key, s => ValueOf(sizes, s.Key))).ToDictionary(p => p.Key, p => p.Value);
        if (File.Exists(viewpoint)) File.Copy(viewpoint, own + ".viewpoint", true);
        else Files.TryDelete(own + ".viewpoint");
        if (!Files.TrySwapIn(own, new JavaScriptSerializer().Serialize(kept))) throw new IOException("Your own settings couldn't be kept, so nothing was changed.");
    }

    void Write(Dictionary<string, string> presets, Dictionary<string, string> sizes)
    {
        SwapIn(viewpoint, presets.Aggregate(Read(viewpoint), (text, p) => With(text, p.Key, p.Value)));
        foreach (var (key, mark) in Sizes)
            if (!File.Exists(options + mark)) File.WriteAllText(options + mark, ValueOf(Read(options), key) ?? "");
        SwapIn(options, sizes.Aggregate(Read(options), (text, p) => With(text, p.Key, p.Value)));
    }

    static void SwapIn(string file, string text)
    {
        var fresh = file + ".rvfriends-new";
        File.WriteAllText(fresh, text, EveryByteStays);
        if (File.Exists(file)) File.Replace(fresh, file, null);
        else File.Move(fresh, file);
    }

    public void PutBack()
    {
        if (!HasOwn) return;
        var kept = HostDesk.Parse(Read(own));
        string Kept(string key) => kept.TryGetValue(key, out var value) ? value as string : null;
        var setByHand = PresetKeys.Any(k => (Kept(k) ?? "Default") == SetByHand) && File.Exists(own + ".viewpoint");
        SwapIn(viewpoint, setByHand ? Read(own + ".viewpoint") : PresetKeys.Aggregate(Read(viewpoint), (text, key) => With(text, key, Kept(key) ?? "Default")));
        if (GameHasOptions) SwapIn(options, Sizes.Aggregate(Read(options), (text, size) => With(text, size.Key, Kept(size.Key))));
        Files.TryDelete(own, own + ".viewpoint");
    }
}

static class Graphics
{
    const string Cards = @"SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}";
    const double SmallCardGb = 3.5, StrongCardGb = 5.5;
    static readonly Regex Strong = new(@"(?i)\bRTX (?!2050)\d{4}|\bGTX (1660|1070|1080|980 Ti)|\bRX (5[67]\d0|6[6-9]\d0|7\d{3}|9\d{3})|\bArc.*\b(A[57]\d{2}|B\d{3})\b", RegexOptions.Compiled);

    public static GraphicsFiles Files => new(Places.Zomboid, Places.InBase("graphics-own.json"));

    public static bool IsExpected(Exception e) => e is IOException or UnauthorizedAccessException or ArgumentException;

    public static GraphicsCard Card()
    {
        var found = new List<GraphicsCard>();
        using var cards = Registry.LocalMachine.OpenSubKey(Cards);
        foreach (var name in cards?.GetSubKeyNames().Where(n => Regex.IsMatch(n, @"^\d{4}$")) ?? new string[0])
        {
            using var card = cards.OpenSubKey(name);
            if (card?.GetValue("HardwareInformation.qwMemorySize") is long bytes && card.GetValue("DriverDesc") is string title) found.Add(new GraphicsCard { Name = title, Bytes = bytes });
        }
        return found.OrderBy(c => c.IsBuiltIn).ThenByDescending(c => c.Bytes).FirstOrDefault();
    }

    public static GraphicsLevel? FitFor(GraphicsCard card)
    {
        if (card == null) return null;
        var gigabytes = card.Bytes / 1073741824.0;
        if (card.IsBuiltIn || gigabytes < SmallCardGb) return GraphicsLevel.Low;
        return gigabytes >= StrongCardGb && Strong.IsMatch(card.Name) ? GraphicsLevel.High : GraphicsLevel.Medium;
    }
}
