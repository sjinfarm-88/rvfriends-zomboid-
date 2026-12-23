namespace RVFriends.Work;

// Zomboid\console.txt: each mod gives a "loading <mod>" line, and the frame number in every line stays 0 until the world runs.
sealed class GameLog
{
    const int HeadBytes = 256, MostBytesAtOnce = 4 << 20;
    static readonly Regex ModLine = new(@"^[^\n>]*LOG  : Mod [^\n>]*> loading ", RegexOptions.Multiline | RegexOptions.Compiled);
    static readonly Regex Frame = new(@"^[A-Z]+ *: *\S+ +f:0*[1-9]", RegexOptions.Multiline | RegexOptions.Compiled);

    readonly string path = Path.Combine(Places.Zomboid, "console.txt");
    readonly long oldLength;
    readonly string oldHead = "";
    bool isNew;
    long readSoFar;

    public int ModsLoaded { get; private set; }
    public bool InTheWorld { get; private set; }

    public GameLog()
    {
        if (!File.Exists(path)) { isNew = true; return; }
        using var stream = Files.OpenShared(path);
        oldLength = stream.Length;
        oldHead = Head(stream);
    }

    string Head(FileStream stream)
    {
        var bytes = new byte[Math.Min(HeadBytes, stream.Length)];
        stream.Seek(0, SeekOrigin.Begin);
        return Convert.ToBase64String(bytes, 0, stream.Read(bytes, 0, bytes.Length));
    }

    public void Read()
    {
        if (!File.Exists(path)) { isNew = true; return; }
        try
        {
            using var stream = Files.OpenShared(path);
            if (!isNew)
            {
                if (stream.Length == oldLength) return;
                if (stream.Length > oldLength && Head(stream) == oldHead) readSoFar = oldLength;
                isNew = true;
            }
            if (stream.Length < readSoFar) readSoFar = 0;
            var bytes = new byte[Math.Min(stream.Length - readSoFar, MostBytesAtOnce)];
            stream.Seek(readSoFar, SeekOrigin.Begin);
            var count = stream.Read(bytes, 0, bytes.Length);
            var end = count > 0 ? Array.LastIndexOf(bytes, (byte)'\n', count - 1) : -1;
            if (end < 0) { if (count == MostBytesAtOnce) readSoFar += count; return; }
            readSoFar += end + 1;
            var text = Encoding.UTF8.GetString(bytes, 0, end + 1);
            ModsLoaded += ModLine.Matches(text).Count;
            InTheWorld |= Frame.IsMatch(text);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }
    }
}
