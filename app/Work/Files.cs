using System.Security.Cryptography;

namespace RVFriends.Work;

static class Files
{
    static readonly UTF8Encoding PlainUtf8 = new(false);

    public static string ReadTrimmed(string path)
    {
        try { return File.Exists(path) ? File.ReadAllText(path).Trim() : ""; }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return ""; }
    }

    public static string ReadShared(string path, long mostBytes)
    {
        using var stream = OpenShared(path);
        if (stream.Length > mostBytes) stream.Seek(-mostBytes, SeekOrigin.End);
        return new StreamReader(stream, Encoding.UTF8).ReadToEnd();
    }

    public static FileStream OpenShared(string path) => new(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);

    public static void Write(string path, string text)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(path));
        using var stream = new FileStream(path, FileMode.Create);
        var bytes = PlainUtf8.GetBytes(text);
        stream.Write(bytes, 0, bytes.Length);
        stream.Flush(true);
    }

    public static bool TryWrite(string path, string text)
    {
        try { Write(path, text); return true; }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return false; }
    }

    public static bool TrySwapIn(string path, string text)
    {
        try
        {
            Write(path + ".new", text);
            if (File.Exists(path)) File.Replace(path + ".new", path, null);
            else File.Move(path + ".new", path);
            return true;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return false; }
    }

    public static void TryDelete(params string[] paths)
    {
        foreach (var path in paths)
        {
            try
            {
                if (Directory.Exists(path)) Directory.Delete(path, true);
                else if (File.Exists(path)) File.Delete(path);
            }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }
        }
    }

    public static string Sha256(string path)
    {
        using var stream = OpenShared(path);
        return Sha256Of(stream);
    }

    public static string Sha256Of(string text) => Sha256Of(new MemoryStream(PlainUtf8.GetBytes(text)));

    static string Sha256Of(Stream stream)
    {
        using var hash = SHA256.Create();
        return string.Concat(hash.ComputeHash(stream).Select(b => b.ToString("x2")));
    }

    // Windows copies a download's "from the internet" mark along with File.Copy; bytes alone leave it behind.
    public static void CopyContent(string from, string to)
    {
        var fresh = to + ".new";
        File.WriteAllBytes(fresh, File.ReadAllBytes(from));
        if (File.Exists(to)) File.Replace(fresh, to, null);
        else File.Move(fresh, to);
    }

    public static void Log(string line)
    {
        try
        {
            Directory.CreateDirectory(Places.Base);
            File.AppendAllText(Places.InBase("app-log.txt"), $"{DateTime.Now:s}  {line}\r\n", PlainUtf8);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }
    }
}
