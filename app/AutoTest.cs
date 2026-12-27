using System.Windows;
using RVFriends.Work;

namespace RVFriends;

// tools\check.ps1 reads one line for each part of RVF_TEST_PLAN: run<number>|<title>|<need>|<failure>|<notes>
static class AutoTest
{
    public static bool On { get; private set; }
    public static string GameFolder => Environment.GetEnvironmentVariable("RVF_TEST_GAME") ?? "";

    public static string Version => Environment.GetEnvironmentVariable("RVF_TEST_VERSION");

    public static async void Run(Shell shell, string resultFile, string pictures)
    {
        On = true;
        var number = 0;
        foreach (var part in (Environment.GetEnvironmentVariable("RVF_TEST_PLAN") ?? "setup").Split(',').Select(p => p.Trim()))
        {
            number++;
            try { await shell.Flow.RunForTest(part); }
            catch (Exception e) { File.AppendAllText(resultFile, $"run{number}|{e}\r\n".Replace("\n", " ")); }
            var run = shell.Flow.Run;
            File.AppendAllText(resultFile, $"run{number}|{shell.Title.Replace("RV Friends - ", "")}|{run.Need}|{run.Failure}|{string.Join(" // ", run.Notes)}\r\n");
            File.AppendAllText(resultFile + ".details.txt", $"==== run {number}\r\n{run.Details}\r\n");
            if (pictures != "") Pictures.Save(shell, Path.Combine(pictures, $"autotest-run{number}.png"));
        }
        shell.CloseForGood();
    }
}
