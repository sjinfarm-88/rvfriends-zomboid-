namespace RVFriends.Work;

sealed class GuestSigns
{
    const int TriesBeforeASign = 2, HoursOfAnEvening = 12, MinutesATryIsNews = 10;

    static string FilePath => Places.InBase("guest-signs.txt");

    public static Guest Next(List<Guest> guests, DateTime now)
    {
        var told = Told(now);
        var stuck = guests.FirstOrDefault(g => g.FailedInARow >= TriesBeforeASign && (now - g.Last.Ended.Value).TotalMinutes <= MinutesATryIsNews && !told.ContainsKey(KeyOf(g)));
        if (stuck == null) return null;
        told[KeyOf(stuck)] = now;
        Files.TryWrite(FilePath, string.Join("\n", told.Select(t => $"{t.Value:s} {t.Key}")));
        return stuck;
    }

    static string KeyOf(Guest guest) => Files.Sha256Of(guest.SteamId == "" ? guest.Name : guest.SteamId);

    static Dictionary<string, DateTime> Told(DateTime now)
    {
        var told = new Dictionary<string, DateTime>();
        foreach (var line in Files.ReadTrimmed(FilePath).Split('\n').Select(l => l.Split(' ')).Where(l => l.Length == 2))
            if (DateTime.TryParse(line[0], System.Globalization.CultureInfo.InvariantCulture, System.Globalization.DateTimeStyles.None, out var at) && (now - at).TotalHours < HoursOfAnEvening) told[line[1].Trim()] = at;
        return told;
    }
}
