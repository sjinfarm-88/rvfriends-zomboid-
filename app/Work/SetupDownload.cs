using System.IO.Compression;

namespace RVFriends.Work;

static class SetupDownload
{
    public static async Task Fetch()
    {
        string zip = Places.InBase("download.zip"), unpacked = Places.InBase("download"), old = Places.InBase("app.old");
        try
        {
            Directory.CreateDirectory(Places.Base);
            Files.TryDelete(zip, unpacked);
            await Web.Download(Places.ZipUrl, zip, 240);
            await Task.Run(() =>
            {
                ZipFile.ExtractToDirectory(zip, unpacked);
                var top = Directory.GetDirectories(unpacked).FirstOrDefault();
                if (top == null || !File.Exists(Path.Combine(top, @"installer\RVFriendsAllInOne.ps1")) || !Versions.IsValid(Files.ReadTrimmed(Path.Combine(top, "version.txt"))))
                    throw new InvalidDataException("The download didn't contain the setup.");
                if (Directory.Exists(old)) Directory.Delete(old, true);
                if (Directory.Exists(Places.Setup)) Directory.Move(Places.Setup, old);
                try { Directory.Move(top, Places.Setup); }
                catch
                {
                    if (Directory.Exists(old) && !Directory.Exists(Places.Setup)) Directory.Move(old, Places.Setup);
                    throw;
                }
            });
        }
        finally { Files.TryDelete(zip, unpacked, old); }
    }
}
