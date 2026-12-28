using System.Collections;
using System.Net;
using System.Net.Http;
using System.Web.Script.Serialization;

namespace RVFriends.Work;

sealed class WorkshopItem
{
    public string Id = "", Title = "", Content = "";
    public DateTime UpdatedUtc;
    public long Bytes;
}

static class Workshop
{
    const int ItemsPerQuestion = 100, QuestionsAtOnce = 10, PatienceSeconds = 30, ClocksAgreeWithinSeconds = 60;
    static readonly DateTime UnixStart = new(1970, 1, 1, 0, 0, 0, DateTimeKind.Utc);
    static readonly string Address = Environment.GetEnvironmentVariable("RVF_WORKSHOP") is { Length: > 0 } other ? other : "https://api.steampowered.com/ISteamRemoteStorage/GetPublishedFileDetails/v1/";
    static readonly Lazy<HttpClient> Client = new(() =>
    {
        var client = new HttpClient(new HttpClientHandler { AutomaticDecompression = DecompressionMethods.GZip | DecompressionMethods.Deflate, MaxConnectionsPerServer = QuestionsAtOnce }) { Timeout = TimeSpan.FromSeconds(PatienceSeconds) };
        client.DefaultRequestHeaders.UserAgent.ParseAdd("RVFriendsApp");
        client.DefaultRequestHeaders.ExpectContinue = false;
        return client;
    });

    public static TimeSpan PcClockAhead { get; private set; }

    public static DateTime Time(string unixSeconds) => UnixStart.AddSeconds(long.TryParse(unixSeconds, out var seconds) ? seconds : 0);

    public static bool IsNoAnswer(Exception e) => e is HttpRequestException or OperationCanceledException or IOException or InvalidDataException or ArgumentException or FormatException;

    public static async Task<List<WorkshopItem>> Ask(IReadOnlyList<string> ids)
    {
        var questions = Enumerable.Range(0, (ids.Count + ItemsPerQuestion - 1) / ItemsPerQuestion).Select(n => AskOnce(ids.Skip(n * ItemsPerQuestion).Take(ItemsPerQuestion).ToList()));
        return (await Task.WhenAll(questions)).SelectMany(items => items).ToList();
    }

    static async Task<List<WorkshopItem>> AskOnce(List<string> ids)
    {
        var question = new Dictionary<string, string> { ["itemcount"] = ids.Count.ToString() };
        for (var i = 0; i < ids.Count; i++) question[$"publishedfileids[{i}]"] = ids[i];
        using var form = new FormUrlEncodedContent(question);
        using var answer = await Client.Value.PostAsync(Address, form);
        answer.EnsureSuccessStatusCode();
        var ahead = DateTime.UtcNow - (answer.Headers.Date?.UtcDateTime ?? DateTime.UtcNow);
        PcClockAhead = Math.Abs(ahead.TotalSeconds) > ClocksAgreeWithinSeconds ? ahead : TimeSpan.Zero;
        return Read(await answer.Content.ReadAsStringAsync());
    }

    // Forced by Steam: an item that was taken down or hidden comes with another result than 1 and without details.
    public static List<WorkshopItem> Read(string json)
    {
        Dictionary<string, object> top;
        try { top = new JavaScriptSerializer { MaxJsonLength = int.MaxValue }.Deserialize<Dictionary<string, object>>(json) ?? new(); }
        catch (Exception e) when (e is ArgumentException or InvalidOperationException or InvalidCastException) { throw new InvalidDataException("the Workshop's answer couldn't be read", e); }
        if (!top.TryGetValue("response", out var response) || response is not Dictionary<string, object> inside || !inside.TryGetValue("publishedfiledetails", out var details) || details is not ArrayList items)
            throw new InvalidDataException("the Workshop answered something else than a list of items");
        return items.OfType<Dictionary<string, object>>().Where(i => HostDesk.Text(i, "result") == "1").Select(i => new WorkshopItem
        {
            Id = HostDesk.Text(i, "publishedfileid"),
            Title = HostDesk.Text(i, "title"),
            Content = HostDesk.Text(i, "hcontent_file"),
            UpdatedUtc = Time(HostDesk.Text(i, "time_updated")),
            Bytes = long.TryParse(HostDesk.Text(i, "file_size"), out var bytes) ? bytes : 0,
        }).ToList();
    }
}
