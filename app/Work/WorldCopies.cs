using System.IO.Compression;
using System.Web.Script.Serialization;

namespace RVFriends.Work;

sealed class WorldCopy
{
    public string File = "", Why = "", Sha256 = "";
    public DateTime SavedAt;
    public long Bytes;
    public int Files;
    public bool StaysForever;
}

// Forced by the game: a world folder with its players.db and the accounts in db\<server>.db belong together.
sealed class WorldCopies
{
    public const long MostBytes = 2L << 30;
    const int NewestGames = 5, DaysWithOneEach = 14, DaysWithOneAWeek = 61, FreeSpaceTimesWorld = 2, SecondsAZipRounds = 2;
    const string WorldPart = "world/", AccountsPart = "db/", SettingsPart = "Server/", OneAtATime = @"Local\RVFriendsWorldCopies";

    readonly string zomboid, server, folder;

    public WorldCopies(string zomboid, string server, string folder) => (this.zomboid, this.server, this.folder) = (zomboid, server, folder);

    string World => Path.Combine(zomboid, "Saves", "Multiplayer", server);
    public string Work => Path.Combine(zomboid, "rvfriends-put-back");
    string SwapNote => Path.Combine(Work, "swapping.txt");
    string AccountsAreOutNote => Path.Combine(Work, "accounts-are-out.txt");
    string OldWorld => Path.Combine(Work, "old", "world");
    string OldAccounts => Path.Combine(Work, "old", "db");
    string Accounts => Path.Combine(zomboid, "db");

    IEnumerable<string> AccountFiles(string of) => Directory.Exists(of) ? Directory.GetFiles(of, server + ".db*") : Enumerable.Empty<string>();
    IEnumerable<string> SettingsFiles => Directory.Exists(Path.Combine(zomboid, "Server")) ? Directory.GetFiles(Path.Combine(zomboid, "Server"), server + "*").Where(f => Regex.IsMatch(Path.GetFileName(f), $@"^{Regex.Escape(server)}(\.ini|_[A-Za-z]+\.lua)$")) : Enumerable.Empty<string>();

    public bool HasWorld => Directory.Exists(World);
    public bool IsHalfway => File.Exists(SwapNote);
    public DateTime? SavedAt => HasWorld && WorldFiles is { Length: > 0 } files ? SaveTime(files) : null;

    FileInfo[] WorldFiles => new DirectoryInfo(World).GetFiles("*", SearchOption.AllDirectories);
    static DateTime SaveTime(FileInfo[] files) => AsAZipKeepsIt(files.Max(f => f.LastWriteTime));

    static T Alone<T>(Func<T> work)
    {
        using var only = new Mutex(false, OneAtATime);
        try { only.WaitOne(); }
        catch (AbandonedMutexException) { }
        try { return work(); }
        finally { only.ReleaseMutex(); }
    }

    public WorldCopy Keep(string why) => Alone(() => KeepAlone(why, false));
    public WorldCopy PutBack(WorldCopy copy) => Alone(() => PutBackAlone(copy));
    public void Recover() => Alone(() => { RecoverAlone(); return true; });
    public int TakeOverGameCopies() => Alone(TakeOverAlone);
    public void ClearOld(DateTime now) => Alone(() =>
    {
        foreach (var copy in ToClear(All(), now, MostBytes)) Files.TryDelete(copy.File, NoteOf(copy.File));
        return true;
    });

    static string NoteOf(string file) => Path.ChangeExtension(file, ".json");

    public List<WorldCopy> All() => !Directory.Exists(folder) ? new() : Directory.GetFiles(folder, "*.json").Select(ReadNote).Where(c => c != null && File.Exists(c.File)).OrderByDescending(c => c.SavedAt).ToList();

    static WorldCopy ReadNote(string note)
    {
        try
        {
            var top = HostDesk.Parse(Files.ReadTrimmed(note));
            return new WorldCopy
            {
                File = Path.ChangeExtension(note, ".zip"),
                Why = HostDesk.Text(top, "why"),
                Sha256 = HostDesk.Text(top, "sha256"),
                SavedAt = HostDesk.Time(top, "saved_at"),
                Bytes = long.Parse(HostDesk.Text(top, "bytes")),
                Files = HostDesk.Number(top, "files"),
                StaysForever = HostDesk.IsTrue(top, "stays_forever"),
            };
        }
        catch (Exception e) when (e is ArgumentException or InvalidOperationException or FormatException or NullReferenceException) { return null; }
    }

    static void WriteNote(WorldCopy copy) => Files.Write(NoteOf(copy.File), new JavaScriptSerializer().Serialize(new
    {
        why = copy.Why, sha256 = copy.Sha256, saved_at = copy.SavedAt.ToString("s"), bytes = copy.Bytes, files = copy.Files, stays_forever = copy.StaysForever,
    }));

    static DateTime AsAZipKeepsIt(DateTime time) => time.AddTicks(-(time.Ticks % TimeSpan.FromSeconds(SecondsAZipRounds).Ticks));

    WorldCopy KeepAlone(string why, bool staysForever)
    {
        RecoverAlone();
        if (!HasWorld) return null;
        var files = WorldFiles;
        if (files.Length == 0) return null;
        var savedAt = SaveTime(files);
        if (All().FirstOrDefault(c => c.SavedAt == savedAt && c.Files == files.Length && IsWhole(c)) is { } same)
        {
            if (staysForever && !same.StaysForever) { same.StaysForever = true; WriteNote(same); }
            return same;
        }
        NeedRoom(folder, files.Sum(f => f.Length));
        return Write(why, staysForever, savedAt, zip =>
        {
            foreach (var file in files) Add(zip, WorldPart + file.FullName.Substring(World.Length + 1).Replace('\\', '/'), file.FullName, file.LastWriteTime);
            foreach (var file in AccountFiles(Accounts)) Add(zip, AccountsPart + Path.GetFileName(file), file, File.GetLastWriteTime(file));
            foreach (var file in SettingsFiles) Add(zip, SettingsPart + Path.GetFileName(file), file, File.GetLastWriteTime(file));
        }, files.Length);
    }

    static void Add(ZipArchive zip, string name, string path, DateTime time)
    {
        using var from = Files.OpenShared(path);
        Add(zip, name, from, time);
    }

    static void Add(ZipArchive zip, string name, Stream from, DateTimeOffset time)
    {
        var entry = zip.CreateEntry(name, CompressionLevel.Fastest);
        entry.LastWriteTime = time;
        using var to = entry.Open();
        from.CopyTo(to);
    }

    WorldCopy Write(string why, bool staysForever, DateTime savedAt, Action<ZipArchive> fill, int worldFiles)
    {
        Directory.CreateDirectory(folder);
        var name = savedAt.ToString("yyyy-MM-dd_HH-mm-ss");
        var file = Path.Combine(folder, name + ".zip");
        for (var i = 2; File.Exists(file); i++) file = Path.Combine(folder, $"{name}_{i}.zip");
        var fresh = file + ".new";
        Files.TryDelete(Directory.GetFiles(folder, "*.new"));
        try
        {
            using (var stream = new FileStream(fresh, FileMode.Create))
            using (var zip = new ZipArchive(stream, ZipArchiveMode.Create)) fill(zip);
            using (var zip = ZipFile.OpenRead(fresh))
                if (WorldEntries(zip).Count != worldFiles) throw new InvalidDataException("The copy of the world came out incomplete.");
            var copy = new WorldCopy { File = file, Why = why, SavedAt = savedAt, Bytes = new FileInfo(fresh).Length, Files = worldFiles, Sha256 = Files.Sha256(fresh), StaysForever = staysForever };
            WriteNote(copy);
            File.Move(fresh, file);
            return copy;
        }
        finally { Files.TryDelete(fresh); }
    }

    static List<ZipArchiveEntry> WorldEntries(ZipArchive zip) => zip.Entries.Where(e => e.FullName.StartsWith(WorldPart, StringComparison.Ordinal)).ToList();

    static bool IsWhole(WorldCopy copy) => new FileInfo(copy.File).Length == copy.Bytes && Files.Sha256(copy.File) == copy.Sha256;

    static void NeedRoom(string where, long worldBytes)
    {
        var drive = new DriveInfo(Path.GetPathRoot(Path.GetFullPath(where)));
        if (drive.AvailableFreeSpace < worldBytes * FreeSpaceTimesWorld) throw new IOException($"Drive {drive.Name} has only {drive.AvailableFreeSpace >> 20} MB free.");
    }

    public static List<WorldCopy> ToClear(List<WorldCopy> all, DateTime now, long mostBytes)
    {
        var mayGo = all.Where(c => !c.StaysForever).OrderByDescending(c => c.SavedAt).ToList();
        IEnumerable<WorldCopy> NewestOfEach(int days, Func<DateTime, int> span) => mayGo.Where(c => (now - c.SavedAt).TotalDays <= days).GroupBy(c => span(c.SavedAt)).Select(g => g.First());
        static int Day(DateTime time) => (int)(time.Date.Ticks / TimeSpan.TicksPerDay);
        var stay = new HashSet<WorldCopy>(mayGo.Take(NewestGames).Concat(NewestOfEach(DaysWithOneEach, Day)).Concat(NewestOfEach(DaysWithOneAWeek, t => Day(t) / 7)));
        var bytes = all.Where(c => c.StaysForever).Sum(c => c.Bytes);
        var isFull = false;
        foreach (var copy in mayGo.Where(stay.Contains).ToList())
        {
            bytes += copy.Bytes;
            isFull |= bytes > mostBytes;
            if (isFull && copy != mayGo[0]) stay.Remove(copy);
        }
        return mayGo.Where(c => !stay.Contains(c)).ToList();
    }

    WorldCopy PutBackAlone(WorldCopy copy)
    {
        RecoverAlone();
        if (!IsWhole(copy)) throw new InvalidDataException("That copy is damaged, so it stays where it is. Nothing was changed.");
        var today = KeepAlone("Before going back", true);
        Files.TryDelete(Work);
        var fresh = Path.Combine(Work, "new");
        Directory.CreateDirectory(fresh);
        NeedRoom(zomboid, copy.Bytes * 4);
        Unpack(copy, fresh);
        if (Directory.Exists(OldWorld) || AccountFiles(OldAccounts).Any()) throw new IOException($"A file in {Work} is held by another program. Nothing was changed.");
        Directory.CreateDirectory(OldAccounts);
        File.WriteAllText(SwapNote, copy.File);
        try
        {
            if (HasWorld) Directory.Move(World, OldWorld);
            foreach (var file in AccountFiles(Accounts)) File.Move(file, Path.Combine(OldAccounts, Path.GetFileName(file)));
            File.WriteAllText(AccountsAreOutNote, "");
            Directory.CreateDirectory(Path.GetDirectoryName(World));
            Directory.Move(Path.Combine(fresh, "world"), World);
            Directory.CreateDirectory(Accounts);
            foreach (var file in AccountFiles(Path.Combine(fresh, "db"))) File.Move(file, Path.Combine(Accounts, Path.GetFileName(file)));
            File.Delete(SwapNote);
        }
        catch { RecoverAlone(); throw; }
        Files.TryDelete(Work);
        return today;
    }

    static void Unpack(WorldCopy copy, string into)
    {
        using var zip = ZipFile.OpenRead(copy.File);
        var root = Path.GetFullPath(into) + Path.DirectorySeparatorChar;
        foreach (var entry in zip.Entries.Where(e => !e.FullName.StartsWith(SettingsPart, StringComparison.Ordinal)))
        {
            var file = Path.GetFullPath(Path.Combine(into, entry.FullName));
            if (!file.StartsWith(root, StringComparison.OrdinalIgnoreCase)) throw new InvalidDataException("That copy holds a file for another folder. Nothing was changed.");
            Directory.CreateDirectory(Path.GetDirectoryName(file));
            entry.ExtractToFile(file);
            if (new FileInfo(file).Length != entry.Length) throw new InvalidDataException("That copy could not be unpacked. Nothing was changed.");
        }
        if (Directory.GetFiles(Path.Combine(into, "world"), "*", SearchOption.AllDirectories).Length != copy.Files) throw new InvalidDataException("That copy is incomplete. Nothing was changed.");
    }

    void RecoverAlone()
    {
        if (!IsHalfway) return;
        if (Directory.Exists(OldWorld))
        {
            if (HasWorld) Directory.Move(World, Path.Combine(Work, "half-put-back-" + Guid.NewGuid().ToString("N")));
            Directory.Move(OldWorld, World);
        }
        if (File.Exists(AccountsAreOutNote)) foreach (var file in AccountFiles(Accounts).ToList()) File.Delete(file);
        foreach (var file in AccountFiles(OldAccounts).ToList()) File.Move(file, Path.Combine(Accounts, Path.GetFileName(file)));
        File.Delete(AccountsAreOutNote);
        File.Delete(SwapNote);
        Files.Log("world: going back had been cut short, so the world from before it is in place again");
    }

    int TakeOverAlone()
    {
        var folderOfGame = Path.Combine(zomboid, "backups", "startup");
        if (All().Count > 0 || !Directory.Exists(folderOfGame)) return 0;
        var taken = 0;
        foreach (var file in Directory.GetFiles(folderOfGame, "backup_*.zip"))
        {
            try { if (TakeOver(file)) taken++; }
            catch (Exception e) when (e is IOException or InvalidDataException or UnauthorizedAccessException) { Files.Log($"world: {Path.GetFileName(file)} of the game couldn't be taken over: {e.Message}"); }
        }
        return taken;
    }

    bool TakeOver(string gameCopy)
    {
        using var from = ZipFile.OpenRead(gameCopy);
        static string Name(ZipArchiveEntry entry) => entry.FullName.Replace('\\', '/');
        var worldFolder = $"Saves/Multiplayer/{server}/";
        var world = from.Entries.Where(e => Name(e).StartsWith(worldFolder, StringComparison.OrdinalIgnoreCase) && !Name(e).EndsWith("/")).ToList();
        if (world.Count == 0) return false;
        var savedAt = AsAZipKeepsIt(world.Max(e => e.LastWriteTime).DateTime);
        if (All().Any(c => c.SavedAt == savedAt)) return false;
        NeedRoom(folder, world.Sum(e => e.Length));
        Write("Copied by the game", false, savedAt, zip =>
        {
            void Take(ZipArchiveEntry entry, string name) { using var stream = entry.Open(); Add(zip, name, stream, entry.LastWriteTime); }
            foreach (var entry in world) Take(entry, WorldPart + Name(entry).Substring(worldFolder.Length));
            foreach (var entry in from.Entries.Where(e => Name(e).StartsWith($"db/{server}.db", StringComparison.OrdinalIgnoreCase))) Take(entry, AccountsPart + Name(entry).Split('/').Last());
        }, world.Count);
        return true;
    }
}
