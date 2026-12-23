namespace RVFriends.Work;

sealed class Change
{
    public string Version = "", Title = "";
    public readonly List<string> Notes = new();
    public bool NeededToJoin;
}

static class Versions
{
    public static bool IsValid(string version) =>
        !string.IsNullOrEmpty(version) && version.Length <= 40 && Regex.IsMatch(version, @"^[0-9A-Za-z][0-9A-Za-z.\-]*$");

    public static bool IsNewer(string one, string two) => Compare(one, two) > 0;

    static int Compare(string one, string two)
    {
        if (string.IsNullOrEmpty(two)) return string.IsNullOrEmpty(one) ? 0 : 1;
        string[] left = one.Split('.'), right = two.Split('.');
        for (var i = 0; i < Math.Max(left.Length, right.Length); i++)
        {
            int l = 0, r = 0;
            if (i < left.Length && !int.TryParse(left[i], out l)) return 1;
            if (i < right.Length && !int.TryParse(right[i], out r)) return 1;
            if (l != r) return l.CompareTo(r);
        }
        return 0;
    }

    public static List<Change> ReadChanges(string text, string newerThan = null)
    {
        var changes = new List<Change>();
        foreach (var line in (text ?? "").Split('\n').Select(l => l.TrimEnd()))
        {
            var head = Regex.Match(line, @"^(\d{4}\.\d{1,2}\.\d{1,2}\.\d+)\s*[-:]?\s*(.*)$");
            if (head.Success)
            {
                changes.Add(new Change { Version = head.Groups[1].Value, Title = head.Groups[2].Value.Trim() });
                continue;
            }
            if (changes.Count == 0 || line.Trim().Length == 0) continue;
            var change = changes[changes.Count - 1];
            var note = Regex.Match(line, @"^\s*-\s+(.*)$");
            if (note.Success) change.Notes.Add(note.Groups[1].Value.Trim());
            else if (change.Notes.Count > 0) change.Notes[change.Notes.Count - 1] += " " + line.Trim();
            else change.Title = (change.Title + " " + line.Trim()).Trim();
        }
        foreach (var change in changes)
            change.NeededToJoin = change.Notes.RemoveAll(n => n.StartsWith("You need this update to join", StringComparison.OrdinalIgnoreCase)) > 0;
        return newerThan == null ? changes : changes.Where(c => IsNewer(c.Version, newerThan)).ToList();
    }

    public static string Local => Files.ReadTrimmed(Places.InSetup("version.txt"));
    public static string SetUp => Files.ReadTrimmed(Places.InBase("installed.txt"));
}
