namespace RVFriends.Work;

enum EndingKind
{
    Fine, ModMissing, ModsNotReady, WorkshopSilent, Character, OtherVersion, TurnedAway, GameGaveUp, NoAnswer, ServerClosed, ConnectionLost,
    WorldStopped, PcMemoryFull, GameMemoryFull, GraphicsDriver, NoView, Froze, Crashed, Unknown,
}

sealed class Ending
{
    static readonly Regex Event = new(@"event=""([^""]*)"" message=""([^""]*)""", RegexOptions.Compiled);
    static readonly Regex GraphicsFile = new(@"^(nvoglv|nvwgf|nvgpucomp|nvlddmkm|atio|atig|amdxx|amdvlk|amdihk|ig\w+icd|igxelp|igc)", RegexOptions.IgnoreCase | RegexOptions.Compiled);
    static readonly Regex OfTheGame = new(@"^(java|javax|jdk|sun|zombie|fmod|se\.krka|org|imgui|gnu|io|astar|jassimp|kotlinx?|okhttp3|okio|oshi|com\.(sun|codahale|fasterxml|google|jcraft|neovisionaries)|de\.(jcm|taimos)|pl\.mjaron|tis\.oxipng|N3D|net\.bytebuddy|me\.zed_0xff)\.", RegexOptions.Compiled);
    static readonly Regex QuotedMethod = new(@"([""'])[\w.$ \[\]]+\([\w.$, \[\]]*\)\1", RegexOptions.Compiled);
    static readonly Regex HarmlessInTheWorld = new(@"(GameWindow\.save|SavefileThumbnail\.createForMP|FMODAmbientWalls\.update)\([^)\n]*\)\.?\s+zombie\.gameStates\.IngameState\.updateInternal\(", RegexOptions.Compiled);
    static readonly Regex NextFullLine = new(@"\n(?=[^\s])", RegexOptions.Compiled);
    const int LinesThatStillCount = 500;

    static readonly HashSet<string> OwnDoing = new() { "exit", "exiting", "exit-saving", "going back to single-player", "lua-connect", "lua-connect-coop", "remote-disconnection-notification", "remote-connection-lost" };
    static readonly HashSet<string> OnlyAsked = new() { "receive-ping", "receive-CustomizationData" };
    const string LetIn = "connection-request-accepted", NobodyThere = "connection-attempt-failed", Closed = "disconnection-notification";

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
    public bool IsAboutGraphicsLoad => Kind is EndingKind.PcMemoryFull or EndingKind.GraphicsDriver;

    public override string ToString() => $"{Kind}{(Mod == "" ? "" : ", mod " + Mod)}{(File == "" ? "" : ", file " + File)}{(Said == "" ? "" : ", said " + Said)}";

    public static Ending Of(Traces traces)
    {
        if (traces.IsOver && !traces.EndedCleanly) return OfAStop(traces);
        if (OfTheWorld(traces) is { } stopped) return stopped;
        var joining = OfJoining(traces);
        return joining.IsFine && NoView(traces) is { } flat ? flat : joining;
    }

    sealed class Try
    {
        public string Reason;
        public bool IsIn;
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
        if (OfTheMainThread(traces) is { } died) return died;
        if (HeapIsFull(LastLines(traces.Console))) return new Ending { Kind = EndingKind.GameMemoryFull };
        if (OfTheWorld(traces) is { } stopped) return stopped;
        if (java != "" || windows != null) return new Ending { Kind = EndingKind.Crashed, File = file, Mod = ModIn(CrashedThread(java, frame.Groups[2].Value), traces) };
        if (traces.Windows.Any(r => r.Kind == "hang")) return new Ending { Kind = EndingKind.Froze };
        return NoView(traces) ?? new Ending { Kind = EndingKind.Unknown };
    }

    static bool HeapIsFull(string text) => text.Contains("java.lang.OutOfMemoryError");

    static string LastLines(string text)
    {
        var from = text.Length;
        for (var line = 0; line < LinesThatStillCount && from > 0; line++) from = text.LastIndexOf('\n', from - 1) is var end and >= 0 ? end : 0;
        return text.Substring(from);
    }

    static Ending OfTheMainThread(Traces traces)
    {
        var from = traces.Console.IndexOf(Traces.MainThreadDied, StringComparison.Ordinal);
        if (from < 0) return null;
        var story = IndentedLinesFrom(traces.Console, Math.Max(from, traces.Console.IndexOf("> Exception thrown", from, StringComparison.Ordinal)));
        return HeapIsFull(story) ? new Ending { Kind = EndingKind.GameMemoryFull } : new Ending { Kind = EndingKind.Crashed, Mod = ModIn(story, traces) };
    }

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
        for (var from = lastWorld; (from = traces.Console.IndexOf(mark, from, StringComparison.Ordinal)) >= 0; from += mark.Length)
        {
            var story = IndentedLinesFrom(traces.Console, from);
            if (HarmlessInTheWorld.IsMatch(story) || LineBefore(traces.Console, from).Contains("IngameState.update caught an exception")) continue;
            return HeapIsFull(story) ? new Ending { Kind = EndingKind.GameMemoryFull } : new Ending { Kind = EndingKind.WorldStopped, Mod = ModIn(story, traces) };
        }
        return null;
    }

    static string LineBefore(string text, int at)
    {
        var end = text.LastIndexOf('\n', at);
        return end <= 0 ? "" : text.Substring(text.LastIndexOf('\n', end - 1) + 1, end - text.LastIndexOf('\n', end - 1) - 1);
    }

    static Ending NoView(Traces traces)
    {
        var from = traces.Console.IndexOf("[Viewpoint] disabled after error while", StringComparison.Ordinal);
        return from < 0 ? null : new Ending { Kind = EndingKind.NoView, Mod = "Viewpoint" };
    }

    static string IndentedLinesFrom(string text, int from)
    {
        var end = NextFullLine.Match(text, from);
        return end.Success ? text.Substring(from, end.Index - from) : text.Substring(from);
    }

    static string ModIn(string story, Traces traces)
    {
        foreach (Match frame in Regex.Matches(QuotedMethod.Replace(story, ""), @"Lua\(\(MOD:(?<mod>.+?)\)\)\.|(?<![\w.$/])(?<class>[A-Za-z_][\w$]*(?:\.[\w$]+)+)\.[\w$<>]+\("))
        {
            if (frame.Groups["mod"].Success) return frame.Groups["mod"].Value;
            var name = frame.Groups["class"].Value;
            if (!OfTheGame.IsMatch(name) && traces.ModWithCode(name) is { Length: > 0 } mod) return mod;
        }
        return "";
    }

    static List<Try> TriesIn(string connections)
    {
        var tries = new List<Try>();
        foreach (Match line in Event.Matches(connections))
        {
            var (what, message, now) = (line.Groups[1].Value, line.Groups[2].Value, tries.LastOrDefault());
            if (what == "RakNet" && message == LetIn) tries.Add(new Try());
            else if (what == "RakNet" && (message is NobodyThere or "incompatible-protocol-version" || Codes.ContainsKey(message))) tries.Add(new Try { Reason = message });
            else if (now == null) continue;
            else if (what == "force-disconnect" && OnlyAsked.Contains(message)) tries.Remove(now);
            else if (what == "force-disconnect" && (now.Reason == null || now.Reason == Closed && !OwnDoing.Contains(message))) now.Reason = message;
            else if (what == "send-packet" && message == "player-connect") now.IsIn = true;
            else if (what == "RakNet") now.Reason ??= message;
        }
        return tries;
    }

    static Ending OfJoining(Traces traces)
    {
        var tries = TriesIn(traces.Connections);
        if (tries.Count == 0) return new Ending();
        var (reason, isIn) = (tries.Last().Reason, tries.Last().IsIn);
        var denials = Regex.Matches(traces.Console, @"ReceiveAccessDenied: (.*?)\.?\r?$", RegexOptions.Multiline);
        if (reason == Closed && !isIn && denials.Count >= tries.Count(t => t.Reason == Closed && !t.IsIn)) return Refusal(denials[denials.Count - 1].Groups[1].Value);
        return reason switch
        {
            null => new Ending(),
            _ when OwnDoing.Contains(reason) => new Ending(),
            "lua-force-disconnect" => new Ending { Kind = EndingKind.GameGaveUp },
            "connect-mod-required" => new Ending { Kind = EndingKind.ModMissing, Mod = Regex.Matches(traces.Console, @"required mod ""(.+?)"" not found\.?\s*\n[^\n]*Disconnecting").Cast<Match>().LastOrDefault()?.Groups[1].Value ?? "" },
            "connect-workshop-canceled" => new Ending { Kind = EndingKind.ModsNotReady },
            "connect-workshop-query" => new Ending { Kind = EndingKind.WorkshopSilent },
            NobodyThere => new Ending { Kind = EndingKind.NoAnswer },
            Closed => new Ending { Kind = isIn ? EndingKind.Fine : EndingKind.ServerClosed },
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
