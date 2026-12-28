using System.ComponentModel;
using System.Web.Script.Serialization;

namespace RVFriends.Work;

sealed class UpdatedMod
{
    public string Id = "", Title = "";
    public DateTime At;

    public string Key => $"{Id} {Title} {At:o}";
}

sealed class HostNews
{
    public int GameProcess;
    public string GameStarted = "";
    public List<UpdatedMod> Mods = new();

    static string FilePath => Places.InBase("host-news.json");

    public static HostNews For(Process game) => new() { GameProcess = game.Id, GameStarted = game.StartTime.ToString("o") };

    // Forced by the game: whoever joins needs the same time stamp per Workshop item as the server had at its start; files don't count.
    public List<UpdatedMod> Learn(DateTime serverStartedUtc, IEnumerable<WorkshopItem> now)
    {
        var fresh = now.Where(i => i.UpdatedUtc > serverStartedUtc).Select(i => new UpdatedMod { Id = i.Id, Title = i.Title, At = i.UpdatedUtc.ToLocalTime() }).Where(m => Mods.All(k => k.Key != m.Key)).ToList();
        Mods = Mods.Where(k => fresh.All(m => m.Id != k.Id)).Concat(fresh).OrderBy(m => m.At).ToList();
        return fresh;
    }

    public string Keys => string.Join("\n", Mods.Select(m => m.Key));

    public void Save()
    {
        if (Mods.Count == 0) Clear();
        else Files.TrySwapIn(FilePath, new JavaScriptSerializer().Serialize(new { game = GameProcess, started = GameStarted, mods = Mods.Select(m => new { id = m.Id, title = m.Title, at = m.At.ToString("o") }).ToArray() }));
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
            Mods = HostDesk.Items(top, "mods").Select(m => new UpdatedMod { Id = HostDesk.Text(m, "id"), Title = HostDesk.Text(m, "title"), At = HostDesk.Time(m, "at") }).ToList(),
        };
    }
}
