namespace RVFriends.Work;

static class Places
{
    public const string Repo = "sjinfarm-88/rvfriends-zomboid-";
    public const string PageUrl = "https://github.com/" + Repo;
    public const string GameId = "108600";
    public const string ServerName = "RV Friends SP Multiplayer";
    public const int ModsGb = 12;

    static string Variable(string name) => Environment.GetEnvironmentVariable(name) ?? "";

    public static readonly string Branch = Variable("RVF_BRANCH") is { Length: > 0 } branch ? branch : "main";
    public static readonly string Base = Variable("RVF_BASE") is { Length: > 0 } folder
        ? folder
        : Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "RVFriends");
    public static readonly string AppFeed = Variable("RVF_APP_FEED") is { Length: > 0 } feed ? feed : PageUrl + "/releases/latest/download";

    public static string RawUrl => $"https://raw.githubusercontent.com/{Repo}/{Branch}";
    public static string ZipUrl => $"https://codeload.github.com/{Repo}/zip/" + (Regex.IsMatch(Branch, "^[0-9a-f]{40}$") ? Branch : "refs/heads/" + Branch);

    public static string InBase(string name) => Path.Combine(Base, name);
    public static string Setup => InBase("app");
    public static string InSetup(string name) => Path.Combine(Setup, name);
    public static string Installer => InSetup(@"installer\RVFriendsAllInOne.ps1");
    public static string HomeExe => InBase("RVFriends.exe");
    public static string OwnExe => Process.GetCurrentProcess().MainModule.FileName;
    public static string OldApp => InBase("RVFriendsApp.ps1");
    public static string OldHostDesk => InBase("RVFriendsHost.ps1");
    public static string PowerShell => Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe");

    public static string UserFolder => Variable("USERPROFILE") is { Length: > 0 } folder ? folder : Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
    public static string Zomboid => Path.Combine(UserFolder, "Zomboid");
    public static bool IsHostPc => File.Exists(Path.Combine(Zomboid, @"Server\RVFriendsSPMP.ini"));
    public static bool IsAtHome => string.Equals(Path.GetFullPath(OwnExe), Path.GetFullPath(HomeExe), StringComparison.OrdinalIgnoreCase);

    public static string AppVersion
    {
        get
        {
            var version = typeof(Places).Assembly.GetName().Version;
            return $"{version.Major}.{version.Minor}.{version.Build}";
        }
    }
}
