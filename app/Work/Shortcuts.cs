namespace RVFriends.Work;

static class Shortcuts
{
    const string About = "Update the RV Friends mod setup, then start Project Zomboid";

    static string In(Environment.SpecialFolder folder, string name) =>
        Path.Combine(Environment.GetFolderPath(folder, Environment.SpecialFolderOption.DoNotVerify), name + ".lnk");
    static string StartupLink => In(Environment.SpecialFolder.Startup, "RV Friends update check");
    static string DesktopLink => In(Environment.SpecialFolder.DesktopDirectory, "RV Friends Zomboid");
    static string MenuLink => In(Environment.SpecialFolder.Programs, "RV Friends Zomboid");

    static void Save(string path, string arguments, string about)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(path));
        dynamic shell = Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell"));
        var link = shell.CreateShortcut(path);
        link.TargetPath = Places.HomeExe;
        link.Arguments = arguments;
        link.WorkingDirectory = Places.Base;
        link.WindowStyle = 1;
        link.Description = about;
        link.IconLocation = Places.HomeExe + ",0";
        link.Save();
    }

    static string ArgumentsOf(string path)
    {
        dynamic shell = Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell"));
        return shell.CreateShortcut(path).Arguments;
    }

    // On the host PC these links keep opening today's app, which still has the hosting tools.
    public static void MakeOwn()
    {
        if (!Places.IsAtHome || Places.IsHostPc) return;
        try
        {
            Save(MenuLink, "", About);
            if (!Settings.DesktopLinkMade || File.Exists(DesktopLink))
            {
                Save(DesktopLink, "", About);
                Settings.DesktopLinkMade = true;
            }
            if (File.Exists(StartupLink)) SetStartup(TellsAboutUpdates, OpensWithWindows);
        }
        catch (Exception e) { Files.Log("shortcuts: " + e.Message); }
    }

    public static bool OpensWithWindows => File.Exists(StartupLink) && ArgumentsOf(StartupLink) == "";
    public static bool TellsAboutUpdates => File.Exists(StartupLink) && !OpensWithWindows;

    public static void SetStartup(bool tellAboutUpdates, bool openWithWindows)
    {
        if (openWithWindows) Save(StartupLink, "", "Opens RV Friends when Windows starts");
        else if (tellAboutUpdates) Save(StartupLink, "-Background", "Tells you when an RV Friends update is ready");
        else Files.TryDelete(StartupLink);
    }

    public static void RemoveStartup() => Files.TryDelete(StartupLink);
}
