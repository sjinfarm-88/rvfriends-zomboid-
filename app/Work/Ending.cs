namespace RVFriends.Work;

enum EndingKind
{
    Fine, ModMissing, ModsNotReady, WorkshopSilent, Character, OtherVersion, TurnedAway, NoAnswer, ServerClosed, ConnectionLost,
    WorldStopped, PcMemoryFull, GameMemoryFull, GraphicsDriver, NoView, Froze, Crashed, Unknown,
}

sealed class Ending
{
    static readonly Regex Event = new(@"event=""([^""]*)"" message=""([^""]*)""", RegexOptions.Compiled);
    static readonly Regex GraphicsFile = new(@"^(nvoglv|nvwgf|nvgpucomp|nvlddmkm|atio|atig|amdxx|amdvlk|amdihk|ig\w+icd|igxelp|igc)", RegexOptions.IgnoreCase | RegexOptions.Compiled);
    static readonly Regex OfTheGame = new(@"^(java|javax|jdk|sun|com\.sun|zombie|fmod|se\.krka|org|imgui|gnu|io|astar|de\.jcm|N3D|net\.bytebuddy|me\.zed_0xff)\.", RegexOptions.Compiled);

    static readonly Dictionary<string, string> Codes = new()
    {
        ["already-connected"] = "Your last visit isn't over yet. Try again in a minute.",
        ["no-free-incoming-connections"] = "The server is full.",
        ["connection-banned"] = "You are banned from this server.",
        ["invalid-password"] = "The server password isn't right.",
        ["connect-debug-used"] = "The game runs in debug mode, and this server doesn't allow that.",
    };

    public EndingKind Kind;
    public string Mod = "", Said = "", File = "";

    public bool IsFine => Kind == EndingKind.Fine;
    public bool IsAStop => Kind >= EndingKind.WorldStopped;
    public bool IsAboutMods => Kind is EndingKind.ModMissing or EndingKind.ModsNotReady;

    public override string ToString() => $"{Kind}{(Mod == "" ? "" : ", mod " + Mod)}{(File == "" ? "" : ", file " + File)}{(Said == "" ? "" : ", said " + Said)}";

    public static Ending Of(Traces traces)
    {
        if (traces.IsOver && !traces.EndedCleanly) return OfAStop(traces);
        if (OfTheWorld(traces) is { } stopped) return stopped;
        var joining = OfJoining(traces);
        return joining.IsFine && NoView(traces) is { } flat ? flat : joining;
    }

    static Ending OfAStop(Traces traces)
    {
        var java = traces.JavaCrash;
        if (Regex.IsMatch(java, "insufficient memory for the Java Runtime|Out of Memory Error")) return new Ending { Kind = EndingKind.PcMemoryFull };
        var frame = Regex.Match(java, @"Problematic frame:\s*\r?\n#\s*(\S)\s+(.*)");
        var file = Regex.Match(frame.Groups[2].Value, @"^\[([^\]+]+)").Groups[1].Value;
        var windows = traces.Windows.FirstOrDefault(r => r.Kind == "crash");
        if (file == "") file = windows?.Module ?? "";
        if (GraphicsFile.IsMatch(file)) return new Ending { Kind = EndingKind.GraphicsDriver, File = file };
        if (HeapIsFull(traces.Console)) return new Ending { Kind = EndingKind.GameMemoryFull };
        if (OfTheWorld(traces) is { } stopped) return stopped;
        if (java != "" || windows != null) return new Ending { Kind = EndingKind.Crashed, File = file, Mod = ModIn(CrashedThread(java, frame.Groups[2].Value), traces) };
        if (traces.Windows.Any(r => r.Kind == "hang")) return new Ending { Kind = EndingKind.Froze };
        return NoView(traces) ?? new Ending { Kind = EndingKind.Unknown };
    }

    static bool HeapIsFull(string text) => text.Contains("java.lang.OutOfMemoryError");

    static string CrashedThread(string java, string frame)
    {
        var from = java.IndexOf("Java frames:", StringComparison.Ordinal);
        if (from < 0) return frame;
        var to = Regex.Match(java.Substring(from), @"\r?\n\s*\r?\n");
        return frame + "\n" + (to.Success ? java.Substring(from, to.Index) : java.Substring(from));
    }

    static Ending OfTheWorld(Traces traces)
    {
        const string mark = "IngameState.updateInternal> Exception thrown";
        var lastWorld = Math.Max(0, traces.Console.LastIndexOf("STATE: exit zombie.gameStates.GameLoadingState", StringComparison.Ordinal));
        var from = traces.Console.IndexOf(mark, lastWorld, StringComparison.Ordinal);
        if (from < 0) return null;
        var story = IndentedLinesFrom(traces.Console, from);
        return HeapIsFull(story) ? new Ending { Kind = EndingKind.GameMemoryFull } : new Ending { Kind = EndingKind.WorldStopped, Mod = ModIn(story, traces) };
    }

    static Ending NoView(Traces traces)
    {
        var from = traces.Console.IndexOf("[Viewpoint] disabled after error while", StringComparison.Ordinal);
        return from < 0 ? null : new Ending { Kind = EndingKind.NoView, Mod = "Viewpoint" };
    }

    static string IndentedLinesFrom(string text, int from)
    {
        var end = Regex.Match(text.Substring(from), @"\n(?=[^\s])");
        return end.Success ? text.Substring(from, end.Index) : text.Substring(from);
    }

    static string ModIn(string story, Traces traces)
    {
        foreach (Match frame in Regex.Matches(story, @"Lua\(\(MOD:(?<mod>.+?)\)\)\.|(?<![\w.$/])(?<class>[A-Za-z_][\w$]*(?:\.[\w$]+)+)\.[\w$<>]+\("))
        {
            if (frame.Groups["mod"].Success) return frame.Groups["mod"].Value;
            var name = frame.Groups["class"].Value;
            if (!OfTheGame.IsMatch(name) && traces.ModWithCode(name) is { Length: > 0 } mod) return mod;
        }
        return "";
    }

    static Ending OfJoining(Traces traces)
    {
        string reason = null;
        var (hasTried, isIn) = (false, false);
        foreach (Match line in Event.Matches(traces.Connections))
        {
            var (what, message) = (line.Groups[1].Value, line.Groups[2].Value);
            if (what == "RakNet" && message is "connection-request-accepted" or "connection-attempt-failed") (hasTried, isIn, reason) = (true, false, message == "connection-request-accepted" ? null : message);
            else if (what == "send-packet" && message == "player-connect") isIn = true;
            else if (what == "force-disconnect" && reason is null or "disconnection-notification") reason = message;
            else if (what == "RakNet") reason ??= message;
        }
        if (!hasTried) return new Ending();
        var denied = Regex.Matches(traces.Console, @"ReceiveAccessDenied: (.*?)\.?\r?$", RegexOptions.Multiline).Cast<Match>().LastOrDefault()?.Groups[1].Value ?? "";
        if (!isIn && denied != "" && reason != "connection-attempt-failed") return Refusal(denied);
        return reason switch
        {
            null or "exit" or "exiting" or "remote-disconnection-notification" or "remote-connection-lost" => new Ending(),
            "connect-mod-required" => new Ending { Kind = EndingKind.ModMissing, Mod = Regex.Matches(traces.Console, @"required mod ""(.+?)"" not found\.?\s*\n[^\n]*Disconnecting").Cast<Match>().LastOrDefault()?.Groups[1].Value ?? "" },
            "connect-workshop-canceled" => new Ending { Kind = EndingKind.ModsNotReady },
            "connect-workshop-query" => new Ending { Kind = EndingKind.WorkshopSilent },
            "connection-attempt-failed" => new Ending { Kind = EndingKind.NoAnswer },
            "disconnection-notification" => new Ending { Kind = isIn ? EndingKind.Fine : EndingKind.ServerClosed },
            "connection-lost" => new Ending { Kind = EndingKind.ConnectionLost },
            "incompatible-protocol-version" => new Ending { Kind = EndingKind.OtherVersion },
            "crash" => new Ending { Kind = EndingKind.WorldStopped },
            _ => Refusal(Codes.TryGetValue(reason, out var words) ? words : Regex.IsMatch(reason, "^[a-z0-9-]+$") ? "" : reason),
        };
    }

    static Ending Refusal(string said) => new()
    {
        Kind = said.IndexOf("player profile", StringComparison.OrdinalIgnoreCase) >= 0 ? EndingKind.Character : Regex.IsMatch(said, @"(?i)\bversion\b") ? EndingKind.OtherVersion : EndingKind.TurnedAway,
        Said = said,
    };
}
