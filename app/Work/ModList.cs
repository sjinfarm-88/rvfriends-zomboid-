using System.Web.Script.Serialization;

namespace RVFriends.Work;

sealed class OwnMod
{
    public string Id = "", Name = "", Version = "", What = "", Section = "";
    public List<Change> History = new();
}

static class ModList
{
    public static List<OwnMod> Read(string setupFolder, List<Change> changes)
    {
        var list = Path.Combine(setupFolder, @"mods\mods.json");
        var mods = File.Exists(list) ? FromList(File.ReadAllText(list)) : FromFolders(Path.Combine(setupFolder, "installer"));
        foreach (var mod in mods) mod.History = changes.Where(c => IsAbout(c, mod)).Take(5).ToList();
        return mods;
    }

    public static List<OwnMod> FromList(string json)
    {
        var mods = new List<OwnMod>();
        var top = new JavaScriptSerializer().Deserialize<Dictionary<string, object>>(json);
        foreach (Dictionary<string, object> section in (System.Collections.IEnumerable)top["sections"])
            foreach (Dictionary<string, object> mod in (System.Collections.IEnumerable)section["mods"])
                mods.Add(new OwnMod { Id = (string)mod["id"], Name = (string)mod["name"], Version = (string)mod["version"], What = (string)mod["what"], Section = (string)section["id"] });
        return mods;
    }

    static List<OwnMod> FromFolders(string folder)
    {
        if (!Directory.Exists(folder)) return new();
        return Directory.GetDirectories(folder, "RVF*").Select(f => Path.Combine(f, @"42\mod.info")).Where(File.Exists).Select(file =>
        {
            var info = File.ReadAllText(file);
            string Value(string key) => Regex.Match(info, $@"(?m)^{key}=(.*?)\s*$").Groups[1].Value;
            return new OwnMod { Id = Value("id"), Name = Value("name"), Version = Value("modversion"), What = Regex.Replace(Value("description"), "<[^>]*>", " ").Trim() };
        }).OrderBy(m => m.Name).ToList();
    }

    static bool IsAbout(Change change, OwnMod mod)
    {
        var name = new Regex($@"\b({Regex.Escape(mod.Name)}|{Regex.Escape(mod.Id)})\b");
        return name.IsMatch(change.Title) || change.Notes.Any(n => name.IsMatch(n));
    }
}
