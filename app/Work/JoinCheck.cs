namespace RVFriends.Work;

sealed class WrongMod
{
    public string Title = "";
    public bool IsMissing;
    public long Bytes;
    public DateTime Updated;
}

sealed class JoinCheck
{
    const int MostSeconds = 10;

    public int Total;
    public List<WrongMod> Wrong = new();

    public List<WrongMod> Missing => Wrong.Where(m => m.IsMissing).ToList();
    public List<WrongMod> Old => Wrong.Where(m => !m.IsMissing).OrderByDescending(m => m.Updated).ToList();

    public static async Task<JoinCheck> Look()
    {
        try
        {
            var library = Steam.GameFolder is { } game ? Path.GetFullPath(Path.Combine(game, @"..\..")) : "";
            var notes = Path.Combine(library, @"workshop\appworkshop_108600.acf");
            var items = Lines(@"installer\playset-items.txt");
            if (!File.Exists(notes) || items.Count == 0) { Files.Log("play: the mods couldn't be compared: there is no list, or no notes of Steam's"); return null; }
            var asking = Task.Run(() => Workshop.Ask(items));
            if (await Task.WhenAny(asking, Task.Delay(TimeSpan.FromSeconds(MostSeconds))) != asking) { Files.Log($"play: the mods weren't compared, the Workshop took longer than {MostSeconds} seconds"); return null; }
            var check = Compare(await asking, Installed(File.ReadAllText(notes)), Path.Combine(library, @"workshop\content\108600"));
            var ours = OwnMods();
            check.Total += ours.Count;
            check.Wrong.AddRange(ours.Where(m => m.Found != m.Mod.Version).Select(m => new WrongMod { Title = m.Mod.Name, IsMissing = m.Found == "" }));
            Files.Log($"play: {check.Total - check.Wrong.Count} of {check.Total} mods are here and current" + (check.Wrong.Count == 0 ? "" : ": " + string.Join(", ", check.Wrong.Select(m => $"{m.Title} ({(m.IsMissing ? "missing" : "old")})"))));
            return check;
        }
        catch (Exception e) { Files.Log("play: the mods couldn't be compared, so the game starts without that: " + (e.InnerException ?? e)); return null; }
    }

    static List<string> Lines(string list) => Files.ReadTrimmed(Places.InSetup(list)).Split(new[] { ';', '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries).Select(l => l.Trim()).ToList();

    public static Dictionary<string, WorkshopItem> Installed(string steamsNotes)
    {
        var from = steamsNotes.IndexOf("\"WorkshopItemsInstalled\"", StringComparison.Ordinal);
        if (from < 0) return new();
        var to = steamsNotes.IndexOf("\"WorkshopItemDetails\"", from, StringComparison.Ordinal);
        var part = to < 0 ? steamsNotes.Substring(from) : steamsNotes.Substring(from, to - from);
        return Regex.Matches(part, @"""(\d+)""\s*\{([^{}]*)\}").Cast<Match>().GroupBy(m => m.Groups[1].Value).Select(same => same.Last()).ToDictionary(m => m.Groups[1].Value, m =>
        {
            string Value(string name) => Regex.Match(m.Groups[2].Value, $@"""{name}""\s+""(\d+)""").Groups[1].Value;
            return new WorkshopItem { Content = Value("manifest"), UpdatedUtc = Workshop.Time(Value("timeupdated")) };
        });
    }

    public static JoinCheck Compare(IReadOnlyCollection<WorkshopItem> wanted, Dictionary<string, WorkshopItem> installed, string contentFolder) => new()
    {
        Total = wanted.Count,
        Wrong = wanted.Select(item =>
        {
            var isHere = installed.TryGetValue(item.Id, out var here) && Directory.Exists(Path.Combine(contentFolder, item.Id));
            return isHere && (here.Content == item.Content || here.UpdatedUtc >= item.UpdatedUtc) ? null : new WrongMod { Title = item.Title, IsMissing = !isHere, Bytes = item.Bytes, Updated = item.UpdatedUtc.ToLocalTime() };
        }).Where(m => m != null).ToList(),
    };

    static List<(OwnMod Mod, string Found)> OwnMods()
    {
        var onServer = new HashSet<string>(Lines(@"installer\playset-mods.txt"));
        return ModList.Read(Places.Setup, new()).Where(m => onServer.Contains(m.Id)).Select(m =>
        {
            var info = Files.ReadTrimmed(Path.Combine(Places.Zomboid, "mods", m.Id, "42", "mod.info"));
            return (m, Regex.Match(info, @"(?m)^modversion=(.*?)\s*$").Groups[1].Value);
        }).ToList();
    }
}
