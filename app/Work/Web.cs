using System.Net.Http;

namespace RVFriends.Work;

static class Web
{
    static readonly HttpClient Client = NewClient();

    static HttpClient NewClient()
    {
        var client = new HttpClient { Timeout = Timeout.InfiniteTimeSpan };
        client.DefaultRequestHeaders.UserAgent.ParseAdd("RVFriendsApp");
        client.DefaultRequestHeaders.CacheControl = new System.Net.Http.Headers.CacheControlHeaderValue { NoCache = true };
        return client;
    }

    static string Fresh(string url) => $"{url}?t={DateTime.UtcNow.Ticks}";

    public static async Task<string> Text(string url, int seconds)
    {
        if (url.StartsWith("file:")) return File.ReadAllText(new Uri(url).LocalPath);
        using var limit = new CancellationTokenSource(TimeSpan.FromSeconds(seconds));
        using var answer = await Client.GetAsync(Fresh(url), limit.Token);
        answer.EnsureSuccessStatusCode();
        return await answer.Content.ReadAsStringAsync();
    }

    public static async Task Download(string url, string toFile, int patienceSeconds, Action<long> onBytes = null)
    {
        if (url.StartsWith("file:")) { File.WriteAllBytes(toFile, File.ReadAllBytes(new Uri(url).LocalPath)); return; }
        using var limit = new CancellationTokenSource(TimeSpan.FromSeconds(patienceSeconds));
        using var answer = await Client.GetAsync(url, HttpCompletionOption.ResponseHeadersRead, limit.Token);
        answer.EnsureSuccessStatusCode();
        using var from = await answer.Content.ReadAsStreamAsync();
        using var stop = limit.Token.Register(answer.Dispose);
        using var to = File.Create(toFile);
        var buffer = new byte[81920];
        long total = 0;
        int count;
        try
        {
            while ((count = await from.ReadAsync(buffer, 0, buffer.Length)) > 0)
            {
                await to.WriteAsync(buffer, 0, count);
                limit.CancelAfter(TimeSpan.FromSeconds(patienceSeconds));
                onBytes?.Invoke(total += count);
            }
        }
        catch (Exception) when (limit.IsCancellationRequested) { throw new IOException("The download stood still."); }
        if (answer.Content.Headers.ContentLength is { } promised && total < promised) throw new IOException("The download stopped before the end.");
    }
}
