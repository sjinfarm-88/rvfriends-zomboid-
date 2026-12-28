namespace RVFriends.Work;

sealed class Trip
{
    public DateTime Started, Ended;
    public int WorldSeconds;
}

sealed class WorldView
{
    public List<WorldCopy> Copies = new();
    public List<Trip> Trips = new();
    public DateTime? SavedAt;
    public string Fingerprint = "";
    public bool IsInUse;

    static readonly TimeSpan SavesUpTo = TimeSpan.FromMinutes(15);

    public WorldCopy Now => Copies.FirstOrDefault(c => c.Fingerprint == Fingerprint);
    public Trip TripOf(WorldCopy copy) => Trips.LastOrDefault(t => t.Started <= copy.SavedAt && copy.SavedAt <= t.Ended + SavesUpTo);
    public List<Trip> TripsAfter(WorldCopy copy) => Trips.Where(t => t.Ended > copy.SavedAt && t != TripOf(copy)).ToList();
}

static class HostWorld
{
    static string Folder => Files.ReadTrimmed(Places.InBase("host-desk-folder.txt")) is { Length: > 0 } desk && Directory.Exists(desk) ? desk : Places.Base;

    public static WorldCopies Copies => new(Places.Zomboid, HostedServer.UsualName, Path.Combine(Folder, "worlds"));
    public static bool IsInUse => Steam.IsGameRunning || HostedServer.Of(Steam.GameFolder ?? "") != null;
    public static bool IsHalfway => Copies.IsHalfway;
    public static bool IsExpected(Exception e) => e is IOException or UnauthorizedAccessException or InvalidDataException or ArgumentException;

    public static WorldView Look()
    {
        var copies = Copies;
        var (savedAt, fingerprint) = copies.Now();
        return new WorldView { Copies = copies.All(), Trips = ReadTrips(), SavedAt = savedAt, Fingerprint = fingerprint, IsInUse = IsInUse };
    }

    public static void TakeOver()
    {
        try
        {
            if (IsInUse) return;
            var copies = Copies;
            copies.Recover();
            if (copies.TakeOverGameCopies() is > 0 and var taken) Files.Log($"world: {taken} copies the game had made itself were taken into the list");
        }
        catch (Exception e) when (IsExpected(e)) { Files.Log("world: the game's own copies couldn't be taken over: " + e.Message); }
    }

    public static string Keep(string why)
    {
        try
        {
            if (IsInUse) return "The game or its server was still open.";
            var began = Stopwatch.StartNew();
            var copies = Copies;
            var copy = copies.Keep(why);
            copies.ClearOld(DateTime.Now, copy);
            if (copy != null) Files.Log($"world: the save of {copy.SavedAt:s} is copied, {copy.Files} files, {copy.Bytes >> 20} MB, looked after in {began.ElapsedMilliseconds} ms ({why})");
            return "";
        }
        catch (Exception e) when (IsExpected(e))
        {
            Files.Log($"world: it couldn't be copied ({why}): {e}");
            return e.Message;
        }
    }

    public static WorldCopy PutBack(WorldCopy copy)
    {
        var today = Copies.PutBack(copy);
        Files.Log($"world: the save of {copy.SavedAt:s} is in place; the world from before stays as {today?.File}");
        return today;
    }

    static List<Trip> ReadTrips()
    {
        var games = Path.Combine(Folder, "games");
        if (!Directory.Exists(games)) return new();
        return Directory.GetDirectories(games).Select(g => ReadTrip(Path.Combine(g, "report.json"))).Where(t => t != null).OrderBy(t => t.Started).ToList();
    }

    static Trip ReadTrip(string report)
    {
        if (Files.ReadTrimmed(report) is not { Length: > 0 } json) return null;
        try
        {
            var top = HostDesk.Parse(json);
            var trip = new Trip { Started = HostDesk.Time(top, "started"), Ended = HostDesk.Time(top, "ended"), WorldSeconds = HostDesk.Number(top, "world_seconds") };
            return HostDesk.IsTrue(top, "hosted") && trip.WorldSeconds > 0 ? trip : null;
        }
        catch (Exception e) when (e is ArgumentException or InvalidOperationException) { return null; }
    }
}
