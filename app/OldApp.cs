using RVFriends.Work;

namespace RVFriends;

// The hosting tools still live in the PowerShell app, so on the host PC Play and Host open that one.
static class OldApp
{
    public static void Open(Shell shell)
    {
        Refresh(@"gui\RVFriendsApp.ps1", Places.OldApp, "# RV Friends app");
        Refresh(@"gui\RVFriendsHost.ps1", Places.OldHostDesk, "# RV Friends host desk");
        Files.Log("host: the hosting tools were opened");
        Program.LetGo();
        Process.Start(new ProcessStartInfo(Places.PowerShell, $"-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File \"{Places.OldApp}\"") { WindowStyle = ProcessWindowStyle.Hidden, WorkingDirectory = Places.Base });
        shell.CloseForGood();
    }

    static void Refresh(string inSetup, string atHome, string firstLine)
    {
        var fresh = Places.InSetup(inSetup);
        if (!File.Exists(fresh) || !File.ReadLines(fresh).First().StartsWith(firstLine)) return;
        if (!File.Exists(atHome) || Files.Sha256(fresh) != Files.Sha256(atHome)) Files.CopyContent(fresh, atHome);
    }
}
