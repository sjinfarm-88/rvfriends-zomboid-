using System.ComponentModel;
using System.Web.Script.Serialization;

namespace RVFriends.Work;

sealed class UpdatedMod
{
    public string Title = "";
    public DateTime At;
}

sealed class ModWatch
{
    readonly Dictionary<string, string> onServer = new();

    public List<UpdatedMod> UpdatedSince(DateTime? serverStartedUtc, IEnumerable<WorkshopItem> now)
    {
        var updated = new List<WorkshopItem>();
        foreach (var item in now)
        {
            var isNewFile = onServer.TryGetValue(item.Id, out var content) && content != item.Content;
            if (isNewFile && item.UpdatedUtc > serverStartedUtc) updated.Add(item);
            else onServer[item.Id] = item.Content;
        }
        return updated.OrderBy(i => i.UpdatedUtc).Select(i => new UpdatedMod { Title = i.Title, At = i.UpdatedUtc.ToLocalTime() }).ToList();
    }
}

sealed class HostNews
{
    public int GameProcess;
    public string GameStarted = "";
    public List<UpdatedMod> Mods = new();

    static string FilePath => Places.InBase("host-news.json");

    public static HostNews For(Process game) => new() { GameProcess = game.Id, GameStarted = game.StartTime.ToString("o") };

    public void Save()
    {
        if (Mods.Count == 0) Clear();
        else Files.TryWrite(FilePath, new JavaScriptSerializer().Serialize(new { game = GameProcess, started = GameStarted, mods = Mods.Select(m => new { title = m.Title, at = m.At.ToString("o") }).ToArray() }));
    }

    public static void Clear() => Files.TryDelete(FilePath);

    public static HostNews Now()
    {
        if (Files.ReadTrimmed(FilePath) is not { Length: > 0 } text) return null;
        try
        {
            var news = Read(text);
            using var game = Process.GetProcessById(news.GameProcess);
            return news.Mods.Count > 0 && game.StartTime.ToString("o") == news.GameStarted ? news : null;
        }
        catch (Exception e) when (e is ArgumentException or InvalidOperationException or Win32Exception) { return null; }
    }

    public static HostNews Read(string json)
    {
        var top = HostDesk.Parse(json);
        return new HostNews
        {
            GameProcess = HostDesk.Number(top, "game"),
            GameStarted = HostDesk.Text(top, "started"),
            Mods = HostDesk.Items(top, "mods").Select(m => new UpdatedMod { Title = HostDesk.Text(m, "title"), At = HostDesk.Time(m, "at") }).ToList(),
        };
    }
}
