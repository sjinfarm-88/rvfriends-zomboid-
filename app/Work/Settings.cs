using System.Web.Script.Serialization;

namespace RVFriends.Work;

// settings.json is shared with the PowerShell app, which writes only its own three names; ours are kept apart.
static class Settings
{
    static readonly JavaScriptSerializer Json = new();
    static Dictionary<string, object> shared = new(), own = new();

    static string SharedFile => Places.InBase("settings.json");
    static string OwnFile => Places.InBase("app-settings.json");

    public static void Load()
    {
        shared = Read(SharedFile);
        own = Read(OwnFile);
    }

    static Dictionary<string, object> Read(string path)
    {
        try { return Json.Deserialize<Dictionary<string, object>>(Files.ReadTrimmed(path)) ?? new(); }
        catch (Exception e) when (e is ArgumentException or InvalidOperationException) { return new(); }
    }

    static string Text(Dictionary<string, object> from, string name) => from.TryGetValue(name, out var value) ? Convert.ToString(value) : "";
    static bool Flag(Dictionary<string, object> from, string name) => from.TryGetValue(name, out var value) && value is true;

    static void Put(Dictionary<string, object> into, string name, object value)
    {
        if (Demo.On) return;
        into[name] = value;
        Files.TryWrite(ReferenceEquals(into, shared) ? SharedFile : OwnFile, Json.Serialize(into));
    }

    public static string GameFolder { get => Text(shared, "gameDir"); set => Put(shared, "gameDir", value); }
    public static bool DesktopLinkMade { get => Flag(shared, "desktopLink"); set => Put(shared, "desktopLink", value); }
    public static double Zoom
    {
        get => shared.TryGetValue("zoom", out var value) && value is IConvertible ? Math.Min(1.6, Math.Max(0.85, Convert.ToDouble(value))) : 1;
        set => Put(shared, "zoom", value);
    }

    public static string InviteCode { get => Text(own, "inviteCode"); set => Put(own, "inviteCode", value); }
    public static string PlayedVersion { get => Text(own, "playedVersion"); set => Put(own, "playedVersion", value); }
    public static string SeenGame { get => Text(own, "seenGame"); set => Put(own, "seenGame", value); }
    public static bool JoinsByItself { get => Flag(own, "joinsByItself"); set => Put(own, "joinsByItself", value); }
}
