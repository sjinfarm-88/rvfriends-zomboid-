using System.Windows;
using System.Windows.Threading;
using RVFriends.Look;
using RVFriends.Work;

namespace RVFriends;

static class Program
{
    const string OneAtATime = @"Local\RVFriendsApp", WakeName = @"Local\RVFriendsAppWake", UndoName = @"Local\RVFriendsAppUndo";
    static Mutex only;

    [STAThread]
    static int Main(string[] arguments)
    {
        string After(string name)
        {
            var at = Array.FindIndex(arguments, a => a.Equals(name, StringComparison.OrdinalIgnoreCase));
            return at < 0 ? null : arguments.ElementAtOrDefault(at + 1) ?? "";
        }
        bool Has(string name) => After(name) != null;

        if (After("-ListDemos") is { } list) { File.WriteAllLines(list, Demo.Names); return 0; }
        if (Has("-Background")) { Notices.CheckAndTell(); return 0; }
        if (HostWatch.IsAskedFor(arguments)) { HostWatch.Run(); return 0; }

        Palette.Forced = After("-Theme") ?? "";
        var pictures = After("-Shot") ?? "";
        var result = After("-AutoTest");
        var demo = After("-Demo");
        Demo.On = demo != null || Has("-TryOut") || pictures != "" && result == null;

        var isRealStart = !Demo.On && result == null;
        if (isRealStart)
        {
            if (Has("-After")) SelfUpdate.ClearUp(After("-After"));
            else if (SelfUpdate.MoveIn()) return 0;
            if (!BecomeTheOnlyOne(Has("-After"), Has("-Undo"))) return 0;
        }
        try { return RunWindow(demo, pictures, result, Has("-TryOut"), Has("-Undo"), isRealStart); }
        catch (Exception e) when (isRealStart)
        {
            Files.Log("FATAL " + e);
            MessageBox.Show($"RV Friends ran into a problem and has to close.\n\n{e.Message}\n\nPlease send Trevor a picture of this message.", "RV Friends", MessageBoxButton.OK, MessageBoxImage.Error);
            return 1;
        }
        finally { LetGo(); }
    }

    static int RunWindow(string demo, string pictures, string result, bool tryOut, bool undo, bool isRealStart)
    {
        Settings.Load();
        var app = new Application { ShutdownMode = ShutdownMode.OnMainWindowClose };
        Palette.Load(app.Resources);
        var shell = new Shell();
        app.MainWindow = shell;
        if (tryOut)
        {
            shell.Flow.ShowDemo("ready");
            shell.Measure(new Size(1000, 700));
            return 0;
        }
        if (isRealStart) app.DispatcherUnhandledException += (_, e) => { Files.Log("UNHANDLED " + e.Exception); e.Handled = true; };

        if (demo != null) shell.Flow.ShowDemo(demo);
        else if (pictures != "" && result == null) shell.Loaded += (_, _) => shell.Dispatcher.BeginInvoke(DispatcherPriority.ApplicationIdle, new Action(() =>
        {
            Pictures.SaveAll(shell, pictures, Palette.Forced == "" ? "auto" : Palette.Forced);
            shell.CloseForGood();
        }));
        else if (result != null) shell.Loaded += (_, _) => AutoTest.Run(shell, result, pictures);
        else
        {
            Shortcuts.MakeOwn();
            ListenForOtherStarts(shell);
            shell.ContentRendered += (_, _) =>
            {
                if (undo) shell.Flow.AskToUndo();
                else shell.Flow.Check();
            };
        }
        shell.Closed += (_, _) => SetupDownload.Stop();
        return app.Run(shell);
    }

    // The PowerShell app holds the same lock, so the two never change the game at the same time.
    static bool BecomeTheOnlyOne(bool wait, bool undo)
    {
        only = new Mutex(false, OneAtATime);
        try { if (only.WaitOne(wait ? 8000 : 0)) return true; }
        catch (AbandonedMutexException) { return true; }
        only.Dispose();
        only = null;
        foreach (var name in undo ? new[] { UndoName, WakeName } : new[] { WakeName })
            if (EventWaitHandle.TryOpenExisting(name, out var other)) using (other) other.Set();
        return false;
    }

    public static bool IsOpen
    {
        get
        {
            var isThere = Mutex.TryOpenExisting(OneAtATime, out var held);
            held?.Dispose();
            return isThere;
        }
    }

    public static void LetGo()
    {
        if (only == null) return;
        try { only.ReleaseMutex(); }
        catch (ApplicationException) { }
        only.Dispose();
        only = null;
    }

    static void ListenForOtherStarts(Shell shell)
    {
        var wake = new EventWaitHandle(false, EventResetMode.AutoReset, WakeName);
        var undo = new EventWaitHandle(false, EventResetMode.AutoReset, UndoName);
        ThreadPool.RegisterWaitForSingleObject(wake, (_, _) => shell.Dispatcher.BeginInvoke(new Action(() =>
        {
            shell.ShowInFront();
            if (undo.WaitOne(0) && !shell.Flow.IsWorking) shell.Flow.AskToUndo();
        })), null, Timeout.Infinite, false);
    }
}
