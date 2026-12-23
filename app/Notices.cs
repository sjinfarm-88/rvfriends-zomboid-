using System.Drawing;
using System.Windows.Forms;
using RVFriends.Work;

namespace RVFriends;

static class Notices
{
    static readonly TimeSpan StaysFor = TimeSpan.FromMinutes(15);

    public static NotifyIcon New() => new() { Icon = Icon.ExtractAssociatedIcon(Places.OwnExe), Text = "RV Friends" };

    // The check at sign-in: one notice when there is something new, and then this process ends.
    public static void CheckAndTell()
    {
        try
        {
            if (Versions.SetUp == "") return;
            var newest = Task.Run(() => Web.Text(Places.RawUrl + "/version.txt", 25)).Result.Trim();
            if (!Versions.IsValid(newest) || !Versions.IsNewer(newest, Versions.Local)) return;
            var title = Versions.ReadChanges(Task.Run(() => Web.Text(Places.RawUrl + "/CHANGES.txt", 25)).Result, Versions.Local).FirstOrDefault()?.Title;
            using var notice = New();
            using var stop = new System.Windows.Forms.Timer { Interval = (int)StaysFor.TotalMilliseconds };
            void Open()
            {
                Process.Start(new ProcessStartInfo(Places.OwnExe) { UseShellExecute = false });
                Application.ExitThread();
            }
            notice.BalloonTipClicked += (_, _) => Open();
            notice.Click += (_, _) => Open();
            stop.Tick += (_, _) => Application.ExitThread();
            notice.Visible = true;
            stop.Start();
            notice.ShowBalloonTip(20000, "An RV Friends update is ready", (title is { Length: > 0 } ? title + ". " : "") + "Click to get it before you play.", ToolTipIcon.None);
            Application.Run();
        }
        catch (Exception e) { Files.Log("background check: " + e.GetBaseException().Message); }
    }
}
