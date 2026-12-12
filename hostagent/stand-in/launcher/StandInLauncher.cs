using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;

// Stand-in for ProjectZomboid64.exe, for tools\check.ps1 -HostAgent and -HostStart.
//
// The game's starter is not java.exe: it starts Java inside its own process (JNI_CreateJavaVM in
// jre64\bin\server\jvm.dll) and then runs the game's main class. This program does the same with the
// stand-in game, and it treats its start line and the variable _JAVA_OPTIONS the way the real starter
// does. That was read from the code of ProjectZomboid64.exe (game 42.22.2) on 2026-12-12:
//   * its arguments are what CommandLineToArgvW makes of the start line, each one turned into the PC's
//     own set of letters (the ANSI code page; a letter that isn't in it becomes a space);
//   * "-pzexeconfig <file>" names another settings file, and both words are taken out;
//   * "+connect <address>" is moved to the end;
//   * a lone "--" may stand there once (with two it says so and answers 1). What stands in front of
//     it are more options for Java, added after the ones from the settings file. What follows it is
//     for the game. With no "--" at all, everything is for the game;
//   * just before Java is started, the variable _JAVA_OPTIONS is deleted.
// The game's wiki describes the "--" under "Startup parameters".
//
// The settings file stands in for ProjectZomboid64.json. It is "<this program's name>.standin.txt"
// next to this program, or the file that -pzexeconfig names, with one "name=value" on each line:
//   mainClass=   the class to run, with slashes
//   classpath=   Java's class path
//   vmArg=       an option for Java (any number of these lines, in their order)
//   javaHome=    where Java is (left out: jre64 in the current folder, as in the real game)
//   says=        a file that gets a copy of everything this program says
//   forget=      a variable to delete before Java starts (it says what the variable held)
// What it says starts with LAUNCHER. It answers 0 when the main class ran to its end.
public static class StandInLauncher {
    [StructLayout(LayoutKind.Sequential)]
    struct JavaVMOption { public IntPtr optionString; public IntPtr extraInfo; }

    [StructLayout(LayoutKind.Sequential)]
    struct JavaVMInitArgs { public int version; public int nOptions; public IntPtr options; public byte ignoreUnrecognized; }

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern IntPtr LoadLibraryW(string fileName);

    [DllImport("kernel32.dll", CharSet = CharSet.Ansi, SetLastError = true, BestFitMapping = false, ThrowOnUnmappableChar = true)]
    static extern IntPtr GetProcAddress(IntPtr module, string procName);

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern bool SetDllDirectoryW(string pathName);

    [DllImport("kernel32.dll")]
    static extern IntPtr GetCommandLineW();

    [DllImport("shell32.dll", SetLastError = true)]
    static extern IntPtr CommandLineToArgvW(IntPtr commandLine, out int count);

    [DllImport("kernel32.dll")]
    static extern IntPtr LocalFree(IntPtr block);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern int WideCharToMultiByte(uint codePage, uint flags, IntPtr wide, int wideLength, byte[] buffer, int bufferSize, byte[] defaultChar, IntPtr usedDefault);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    delegate int CreateJavaVMFn(out IntPtr vm, out IntPtr env, ref JavaVMInitArgs args);

    // The functions of JNI that are used here, by their place in JNI's table of functions (jni.h).
    const int FIND_CLASS = 6, EXCEPTION_DESCRIBE = 16, GET_STATIC_METHOD_ID = 113, CALL_STATIC_VOID_METHOD_A = 143;
    const int NEW_STRING_UTF = 167, NEW_OBJECT_ARRAY = 172, SET_OBJECT_ARRAY_ELEMENT = 174, EXCEPTION_CHECK = 228;
    const int DESTROY_JAVA_VM = 3;

    [UnmanagedFunctionPointer(CallingConvention.StdCall, CharSet = CharSet.Ansi, BestFitMapping = false, ThrowOnUnmappableChar = true)]
    delegate IntPtr FindClassFn(IntPtr env, string name);

    [UnmanagedFunctionPointer(CallingConvention.StdCall, CharSet = CharSet.Ansi, BestFitMapping = false, ThrowOnUnmappableChar = true)]
    delegate IntPtr GetStaticMethodIDFn(IntPtr env, IntPtr cls, string name, string sig);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    delegate void CallStaticVoidMethodAFn(IntPtr env, IntPtr cls, IntPtr method, IntPtr args);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    delegate IntPtr NewStringUTFFn(IntPtr env, IntPtr text);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    delegate IntPtr NewObjectArrayFn(IntPtr env, int length, IntPtr cls, IntPtr init);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    delegate void SetObjectArrayElementFn(IntPtr env, IntPtr array, int index, IntPtr value);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    delegate byte ExceptionCheckFn(IntPtr env);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    delegate void ExceptionDescribeFn(IntPtr env);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    delegate int DestroyJavaVMFn(IntPtr vm);

    // JNIEnv* and JavaVM* both point at a pointer to their table of functions.
    static Delegate Fn(IntPtr handle, int index, Type type) {
        IntPtr table = Marshal.ReadIntPtr(handle);
        return Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(table, index * IntPtr.Size), type);
    }

    static string saysFile = null;

    static void Say(string line) {
        Console.WriteLine("LAUNCHER " + line);
        Console.Out.Flush();
        if (saysFile != null) {
            try { File.AppendAllText(saysFile, "LAUNCHER " + line + "\r\n"); } catch (Exception) { }
        }
    }

    // The arguments as the real starter gets them: what CommandLineToArgvW makes of the start line,
    // without the program's own name, each one through the ANSI code page.
    static List<string> OwnArguments() {
        List<string> list = new List<string>();
        int count;
        IntPtr block = CommandLineToArgvW(GetCommandLineW(), out count);
        if (block == IntPtr.Zero) { return list; }
        try {
            for (int i = 1; i < count; i++) {
                IntPtr wide = Marshal.ReadIntPtr(block, i * IntPtr.Size);
                int length = 0;
                while (Marshal.ReadInt16(wide, length * 2) != 0) { length++; }
                byte[] buffer = new byte[length * 2 + 1];
                int written = length == 0 ? 0 : WideCharToMultiByte(0, 0, wide, length, buffer, buffer.Length, new byte[] { 0x20 }, IntPtr.Zero);
                list.Add(Encoding.Default.GetString(buffer, 0, written));
            }
        } finally {
            LocalFree(block);
        }
        return list;
    }

    static IntPtr AnsiText(string text) {
        byte[] bytes = Encoding.Default.GetBytes(text);
        IntPtr block = Marshal.AllocHGlobal(bytes.Length + 1);
        Marshal.Copy(bytes, 0, block, bytes.Length);
        Marshal.WriteByte(block, bytes.Length, 0);
        return block;
    }

    public static int Main() {
        try {
            List<string> args = OwnArguments();
            string own = System.Reflection.Assembly.GetEntryAssembly().Location;
            string settingsFile = Path.Combine(Path.GetDirectoryName(own), Path.GetFileNameWithoutExtension(own) + ".standin.txt");
            for (int i = 0; i < args.Count; i++) {
                if (args[i] == "-pzexeconfig") {
                    if (i < args.Count - 1) { settingsFile = args[i + 1]; args.RemoveAt(i + 1); }
                    args.RemoveAt(i);
                    i--;
                }
            }
            string mainClass = null, classPath = null, javaHome = null;
            List<string> vmArgs = new List<string>();
            List<string> forget = new List<string>();
            foreach (string raw in File.ReadAllLines(settingsFile)) {
                string line = raw.Trim();
                int at = line.IndexOf('=');
                if (line.Length == 0 || line.StartsWith("#") || at < 1) { continue; }
                string name = line.Substring(0, at), value = line.Substring(at + 1);
                if (name == "mainClass") { mainClass = value; }
                else if (name == "classpath") { classPath = value; }
                else if (name == "vmArg") { vmArgs.Add(value); }
                else if (name == "javaHome") { javaHome = value; }
                else if (name == "says") { saysFile = value; }
                else if (name == "forget") { forget.Add(value); }
            }
            Say("start line: " + Marshal.PtrToStringUni(GetCommandLineW()));
            Say("settings: " + settingsFile);
            Say("folder: " + Environment.CurrentDirectory);
            if (IntPtr.Size != 8) { Say("this is not a 64-bit process"); return 3; }
            if (mainClass == null || classPath == null) { Say("the settings file must name mainClass and classpath"); return 3; }

            // "+connect <address>" goes to the end.
            string connectTo = null;
            for (int i = 0; i < args.Count - 1; i++) {
                if (args[i] == "+connect") {
                    connectTo = args[i + 1];
                    args.RemoveAt(i + 1);
                    args.RemoveAt(i);
                    i--;
                }
            }
            if (connectTo != null) { args.Add("+connect"); args.Add(connectTo); }

            // A lone "--": in front of it, options for Java; after it, what is for the game.
            int dashes = -1;
            for (int i = 0; i < args.Count; i++) {
                if (args[i] == "--") {
                    if (dashes != -1) { Say("more than one -- found"); return 1; }
                    dashes = i;
                }
            }
            int forJava = dashes == -1 ? 0 : dashes;
            int firstForGame = dashes == -1 ? 0 : dashes + 1;

            string home = javaHome != null ? javaHome : Path.Combine(Environment.CurrentDirectory, "jre64");
            SetDllDirectoryW(Path.Combine(home, "bin"));
            IntPtr jvm = LoadLibraryW(Path.Combine(home, "bin\\server\\jvm.dll"));
            if (jvm == IntPtr.Zero) { Say("Couldn't load jvm.dll from " + home + " (Windows error " + Marshal.GetLastWin32Error() + ")"); return 4; }
            IntPtr create = GetProcAddress(jvm, "JNI_CreateJavaVM");
            if (create == IntPtr.Zero) { Say("Couldn't find JNI_CreateJavaVM function"); return 5; }

            List<string> options = new List<string>();
            options.Add("-Djava.class.path=" + classPath);
            foreach (string vmArg in vmArgs) {
                Say("vmArg (settings) " + options.Count + ": " + vmArg);
                options.Add(vmArg);
            }
            for (int i = 0; i < forJava; i++) {
                Say("vmArg (args) " + options.Count + ": " + args[i]);
                options.Add(args[i]);
            }
            int optionSize = Marshal.SizeOf(typeof(JavaVMOption));
            IntPtr optionBlock = Marshal.AllocHGlobal(optionSize * options.Count);
            for (int i = 0; i < options.Count; i++) {
                JavaVMOption option = new JavaVMOption();
                option.optionString = AnsiText(options[i]);
                option.extraInfo = IntPtr.Zero;
                Marshal.StructureToPtr(option, new IntPtr(optionBlock.ToInt64() + (long)i * optionSize), false);
            }
            JavaVMInitArgs initArgs = new JavaVMInitArgs();
            initArgs.version = 0x00010006;      // JNI_VERSION_1_6, as the real starter asks for
            initArgs.nOptions = options.Count;
            initArgs.options = optionBlock;
            initArgs.ignoreUnrecognized = 0;

            foreach (string name in forget) {
                Say("forgets " + name + " (it held: " + Environment.GetEnvironmentVariable(name) + ")");
                Environment.SetEnvironmentVariable(name, null);
            }
            if (Environment.GetEnvironmentVariable("_JAVA_OPTIONS") != null) {
                Say("set _JAVA_OPTIONS=");
                Environment.SetEnvironmentVariable("_JAVA_OPTIONS", null);
            }

            IntPtr vm, env;
            CreateJavaVMFn createVm = (CreateJavaVMFn)Marshal.GetDelegateForFunctionPointer(create, typeof(CreateJavaVMFn));
            int answer = createVm(out vm, out env, ref initArgs);
            if (answer != 0) { Say("Failed to create Java VM (JNI_CreateJavaVM answered " + answer + ")"); return 6; }
            Say("Java runs inside process " + System.Diagnostics.Process.GetCurrentProcess().Id);

            FindClassFn findClass = (FindClassFn)Fn(env, FIND_CLASS, typeof(FindClassFn));
            ExceptionCheckFn exceptionCheck = (ExceptionCheckFn)Fn(env, EXCEPTION_CHECK, typeof(ExceptionCheckFn));
            ExceptionDescribeFn exceptionDescribe = (ExceptionDescribeFn)Fn(env, EXCEPTION_DESCRIBE, typeof(ExceptionDescribeFn));
            GetStaticMethodIDFn getStaticMethod = (GetStaticMethodIDFn)Fn(env, GET_STATIC_METHOD_ID, typeof(GetStaticMethodIDFn));
            NewObjectArrayFn newObjectArray = (NewObjectArrayFn)Fn(env, NEW_OBJECT_ARRAY, typeof(NewObjectArrayFn));
            NewStringUTFFn newString = (NewStringUTFFn)Fn(env, NEW_STRING_UTF, typeof(NewStringUTFFn));
            SetObjectArrayElementFn setElement = (SetObjectArrayElementFn)Fn(env, SET_OBJECT_ARRAY_ELEMENT, typeof(SetObjectArrayElementFn));
            CallStaticVoidMethodAFn callStaticVoid = (CallStaticVoidMethodAFn)Fn(env, CALL_STATIC_VOID_METHOD_A, typeof(CallStaticVoidMethodAFn));
            DestroyJavaVMFn destroyVm = (DestroyJavaVMFn)Fn(vm, DESTROY_JAVA_VM, typeof(DestroyJavaVMFn));

            int result = 0;
            IntPtr stringCls = findClass(env, "java/lang/String");
            IntPtr javaArgs = stringCls == IntPtr.Zero ? IntPtr.Zero : newObjectArray(env, args.Count - firstForGame, stringCls, IntPtr.Zero);
            if (javaArgs != IntPtr.Zero) {
                for (int i = firstForGame; i < args.Count; i++) {
                    setElement(env, javaArgs, i - firstForGame, newString(env, AnsiText(args[i])));
                    Say("arg: " + args[i]);
                }
            }
            IntPtr mainCls = javaArgs == IntPtr.Zero ? IntPtr.Zero : findClass(env, mainClass);
            IntPtr mainMethod = mainCls == IntPtr.Zero ? IntPtr.Zero : getStaticMethod(env, mainCls, "main", "([Ljava/lang/String;)V");
            if (mainMethod == IntPtr.Zero) {
                exceptionDescribe(env);
                Say("Failed to find class " + mainClass + ", or its main() method");
                result = 7;
            } else {
                IntPtr callArgs = Marshal.AllocHGlobal(8);
                Marshal.WriteIntPtr(callArgs, javaArgs);
                callStaticVoid(env, mainCls, mainMethod, callArgs);
                if (exceptionCheck(env) != 0) {
                    exceptionDescribe(env);
                    Say("the main class ended with an exception");
                    result = 8;
                }
            }
            destroyVm(vm);
            Say("done, answer " + result);
            return result;
        } catch (Exception e) {
            Say("failed: " + e);
            return 2;
        }
    }
}
