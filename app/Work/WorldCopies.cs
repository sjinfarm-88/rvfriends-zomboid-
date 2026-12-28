using System.IO.Compression;
using System.Web.Script.Serialization;

namespace RVFriends.Work;

sealed class WorldCopy
{
    public string File = "", Why = "", Sha256 = "", Fingerprint = "";
    public DateTime SavedAt;
    public long Bytes;
    public int Files;
    public bool StaysForever;
    public bool HasWorld => Files > 0;
}

// Forced by the game: a world folder with its players.db and the accounts in db\<server>.db belong together.
sealed class WorldCopies
{
    public const long MostBytes = 2L << 30;
    const int NewestGames = 5, DaysWithOneEach = 14, DaysWithOneAWeek = 61, FreeSpaceTimesWorld = 2, SecondsAZipRounds = 2, AlwaysStay = 2;
    const string WorldPart = "world/", AccountsPart = "db/", SettingsPart = "Server/", OneAtATime = @"Local\RVFriendsWorldCopies";

    static readonly DateTime FirstZipTime = new(1980, 1, 1), LastZipTime = new(2107, 12, 31, 23, 59, 58);

    readonly string zomboid, server, folder;

    public WorldCopies(string zomboid, string server, string folder) => (this.zomboid, this.server, this.folder) = (zomboid, server, folder);

    string World => Path.Combine(zomboid, "Saves", "Multiplayer", server);
    public string Work => Path.Combine(zomboid, "rvfriends-put-back");
    string SwapNote => Path.Combine(Work, "swapping.txt");
    string AccountsAreOutNote => Path.Combine(Work, "accounts-are-out.txt");
    string NoWorldNote => Path.Combine(Work, "there-was-no-world.txt");
    string OldWorld => Path.Combine(Work, "old", "world");
    string OldAccounts => Path.Combine(Work, "old", "db");
    string Accounts => Path.Combine(zomboid, "db");

    IEnumerable<string> AccountFiles(string of) => Directory.Exists(of) ? Directory.GetFiles(of, server + ".db*") : Enumerable.Empty<string>();
    IEnumerable<string> SettingsFiles => Directory.Exists(Path.Combine(zomboid, "Server")) ? Directory.GetFiles(Path.Combine(zomboid, "Server"), server + "*").Where(f => Regex.IsMatch(Path.GetFileName(f), $@"^{Regex.Escape(server)}(\.ini|_[A-Za-z]+\.lua)$")) : Enumerable.Empty<string>();

    public bool HasWorld => Directory.Exists(World);
    public bool IsHalfway => File.Exists(SwapNote);

    sealed class Part
    {
        public string Name;
        public FileInfo File;
        public bool IsWorld => Name.StartsWith(WorldPart, StringComparison.Ordinal);
    }

    List<Part> Present() => (HasWorld ? new DirectoryInfo(World).GetFiles("*", SearchOption.AllDirectories) : new FileInfo[0])
        .Select(f => new Part { Name = WorldPart + f.FullName.Substring(World.Length + 1).Replace('\\', '/'), File = f })
        .Concat(AccountFiles(Accounts).Select(f => new Part { Name = AccountsPart + Path.GetFileName(f), File = new FileInfo(f) })).ToList();

    public (DateTime? SavedAt, string Fingerprint) Now()
    {
        var present = Present();
        return present.Any(p => p.IsWorld) ? (SaveTime(present), Fingerprint(Lines(present))) : (null, "");
    }

    static DateTime SaveTime(List<Part> parts) => SaveTime((parts.Any(p => p.IsWorld) ? parts.Where(p => p.IsWorld) : parts).Select(p => p.File.LastWriteTime));
    static DateTime SaveTime(IEnumerable<DateTime> times) => AsAZipKeepsIt(times.Where(t => t <= DateTime.Now.AddDays(1)).DefaultIfEmpty(DateTime.Now).Max());

    static string Line(string name, long length, DateTime time) => $"{name}|{length}|{AsAZipKeepsIt(time).ToUniversalTime().Ticks}";
    static IEnumerable<string> Lines(List<Part> parts) => parts.Select(p => Line(p.Name, p.File.Length, p.File.LastWriteTime));
    static string Fingerprint(IEnumerable<string> lines) => Files.Sha256Of(string.Join("\n", lines.OrderBy(l => l, StringComparer.Ordinal)));

    public static bool IsExpected(Exception e) => e is IOException or UnauthorizedAccessException or InvalidDataException or ArgumentException;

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
    public void ClearOld(DateTime now, WorldCopy justMade) => Alone(() =>
    {
        foreach (var copy in ToClear(All(), now, MostBytes).Where(c => c.File != justMade?.File)) Files.TryDelete(copy.File, NoteOf(copy.File));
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
                Fingerprint = HostDesk.Text(top, "fingerprint"),
                SavedAt = HostDesk.Time(top, "saved_at"),
                Bytes = long.Parse(HostDesk.Text(top, "bytes")),
                Files = HostDesk.Number(top, "files"),
                StaysForever = HostDesk.IsTrue(top, "stays_forever"),
            };
        }
        catch (Exception e) when (e is ArgumentException or InvalidOperationException or FormatException or OverflowException or InvalidCastException or NullReferenceException) { return null; }
    }

    static void WriteNote(WorldCopy copy)
    {
        var note = new { why = copy.Why, sha256 = copy.Sha256, fingerprint = copy.Fingerprint, saved_at = copy.SavedAt.ToString("s"), bytes = copy.Bytes, files = copy.Files, stays_forever = copy.StaysForever };
        if (!Files.TrySwapIn(NoteOf(copy.File), new JavaScriptSerializer().Serialize(note))) throw new IOException($"The note beside {Path.GetFileName(copy.File)} couldn't be written.");
    }

    static DateTime AsAZipKeepsIt(DateTime time) => time < FirstZipTime ? FirstZipTime : time > LastZipTime ? LastZipTime : time.AddTicks(-(time.Ticks % TimeSpan.FromSeconds(SecondsAZipRounds).Ticks));

    WorldCopy KeepAlone(string why, bool staysForever)
    {
        RecoverAlone();
        var present = Present();
        if (present.Count == 0 || !staysForever && !present.Any(p => p.IsWorld)) return null;
        var fingerprint = Fingerprint(Lines(present));
        if (All().FirstOrDefault(c => c.Fingerprint == fingerprint && IsWhole(c)) is { } same)
        {
            if (staysForever && !same.StaysForever) { same.StaysForever = true; WriteNote(same); }
            return same;
        }
        return Write(why, staysForever, present);
    }

    WorldCopy Write(string why, bool staysForever, List<Part> present)
    {
        NeedRoom(folder, present.Sum(p => p.File.Length));
        return Write(why, staysForever, SaveTime(present), Fingerprint(Lines(present)), zip =>
        {
            foreach (var part in present) Add(zip, part.Name, part.File.FullName, part.File.LastWriteTime);
            foreach (var file in SettingsFiles) Add(zip, SettingsPart + Path.GetFileName(file), file, File.GetLastWriteTime(file));
        }, present.Count(p => p.IsWorld));
    }

    static void Add(ZipArchive zip, string name, string path, DateTime time)
    {
        using var from = Files.OpenShared(path);
        Add(zip, name, from, time);
    }

    static void Add(ZipArchive zip, string name, Stream from, DateTime time)
    {
        var entry = zip.CreateEntry(name, CompressionLevel.Fastest);
        entry.LastWriteTime = AsAZipKeepsIt(time);
        using var to = entry.Open();
        from.CopyTo(to);
    }

    WorldCopy Write(string why, bool staysForever, DateTime savedAt, string fingerprint, Action<ZipArchive> fill, int worldFiles)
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
            {
                using (var zip = new ZipArchive(stream, ZipArchiveMode.Create, true)) fill(zip);
                stream.Flush(true);
            }
            using (var zip = ZipFile.OpenRead(fresh))
                if (WorldEntries(zip).Count != worldFiles) throw new InvalidDataException("The copy of the world came out incomplete.");
            var copy = new WorldCopy { File = file, Why = why, SavedAt = savedAt, Bytes = new FileInfo(fresh).Length, Files = worldFiles, Sha256 = Files.Sha256(fresh), Fingerprint = fingerprint, StaysForever = staysForever };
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
            if (isFull && mayGo.IndexOf(copy) >= AlwaysStay) stay.Remove(copy);
        }
        return mayGo.Where(c => !stay.Contains(c)).ToList();
    }

    WorldCopy PutBackAlone(WorldCopy copy)
    {
        RecoverAlone();
        if (!copy.HasWorld) throw new InvalidDataException("That copy holds only the players' accounts, no world. Nothing was changed.");
        if (!IsWhole(copy)) throw new InvalidDataException("That copy is damaged, so it stays where it is. Nothing was changed.");
        var today = KeepAlone("Before going back", true);
        Files.TryDelete(Work);
        var fresh = Path.Combine(Work, "new");
        Directory.CreateDirectory(fresh);
        NeedRoom(zomboid, copy.Bytes * 4);
        Unpack(copy, fresh);
        if (Directory.Exists(OldWorld) || AccountFiles(OldAccounts).Any()) throw new IOException($"A file in {Work} is held by another program. Nothing was changed.");
        Directory.CreateDirectory(OldAccounts);
        File.Delete(NoWorldNote);
        if (!HasWorld) File.WriteAllText(NoWorldNote, "");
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
        Directory.CreateDirectory(Path.Combine(into, "world"));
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
        KeepWhatRecoveringReplaces();
        if (TakesWorldAway) Directory.Move(World, Path.Combine(Work, "half-put-back-" + Guid.NewGuid().ToString("N")));
        if (Directory.Exists(OldWorld)) Directory.Move(OldWorld, World);
        if (File.Exists(AccountsAreOutNote)) foreach (var file in AccountFiles(Accounts).ToList()) File.Delete(file);
        File.Delete(AccountsAreOutNote);
        foreach (var file in AccountFiles(OldAccounts).ToList())
        {
            var place = Path.Combine(Accounts, Path.GetFileName(file));
            File.Delete(place);
            File.Move(file, place);
        }
        File.Delete(SwapNote);
        Files.Log("world: going back had been cut short, so the world from before it is in place again");
    }

    bool TakesWorldAway => HasWorld && (Directory.Exists(OldWorld) || File.Exists(NoWorldNote));

    void KeepWhatRecoveringReplaces()
    {
        var present = Present();
        var old = new HashSet<string>(AccountFiles(OldAccounts).Select(Path.GetFileName), StringComparer.OrdinalIgnoreCase);
        var replacesWorld = TakesWorldAway && present.Any(p => p.IsWorld);
        var replacesAccounts = present.Any(p => !p.IsWorld && (File.Exists(AccountsAreOutNote) || old.Contains(p.File.Name)));
        var lines = Lines(present.Where(p => p.IsWorld ? replacesWorld : replacesAccounts).ToList()).ToList();
        if (lines.Count > 0 && !All().Any(c => HoldsAll(c, lines))) Write("Played while going back was cut short", true, present);
    }

    static bool HoldsAll(WorldCopy copy, List<string> lines)
    {
        try
        {
            using var zip = ZipFile.OpenRead(copy.File);
            var held = new HashSet<string>(zip.Entries.Select(e => Line(e.FullName, e.Length, e.LastWriteTime.LocalDateTime)));
            return lines.All(held.Contains) && IsWhole(copy);
        }
        catch (Exception e) when (IsExpected(e)) { return false; }
    }

    int TakeOverAlone()
    {
        var folderOfGame = Path.Combine(zomboid, "backups", "startup");
        if (All().Count > 0 || !Directory.Exists(folderOfGame)) return 0;
        var taken = 0;
        foreach (var file in Directory.GetFiles(folderOfGame, "backup_*.zip"))
        {
            try { if (TakeOver(file)) taken++; }
            catch (Exception e) when (IsExpected(e)) { Files.Log($"world: {Path.GetFileName(file)} of the game couldn't be taken over: {e.Message}"); }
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
        var parts = world.ToDictionary(e => WorldPart + Name(e).Substring(worldFolder.Length));
        foreach (var entry in from.Entries.Where(e => Name(e).StartsWith($"db/{server}.db", StringComparison.OrdinalIgnoreCase))) parts[AccountsPart + Name(entry).Split('/').Last()] = entry;
        var fingerprint = Fingerprint(parts.Select(p => Line(p.Key, p.Value.Length, p.Value.LastWriteTime.LocalDateTime)));
        if (All().Any(c => c.Fingerprint == fingerprint)) return false;
        NeedRoom(folder, world.Sum(e => e.Length));
        Write("Copied by the game", false, SaveTime(world.Select(e => e.LastWriteTime.LocalDateTime)), fingerprint, zip =>
        {
            foreach (var part in parts)
            {
                using var stream = part.Value.Open();
                Add(zip, part.Key, stream, part.Value.LastWriteTime.LocalDateTime);
            }
        }, world.Count);
        return true;
    }
}
