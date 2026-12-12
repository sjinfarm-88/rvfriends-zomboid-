package rvfriends.hostagent;

import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.lang.instrument.Instrumentation;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.lang.reflect.Modifier;
import java.nio.charset.StandardCharsets;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.HashSet;
import java.util.Iterator;
import java.util.Optional;
import java.util.Set;
import java.util.concurrent.atomic.AtomicBoolean;

/**
 * RV Friends host agent.
 *
 * Project Zomboid's in-game Host starts the server as a child process
 * (zombie.network.CoopMaster.launchServer) and reads the child's standard
 * output, but never its standard error. On Windows that error pipe holds
 * 4120 bytes. Once the server has written that much to it, the next write
 * waits for ever and the server stops (seen as the Host screen staying on
 * "Downloaded X of Y").
 *
 * This agent does the one thing the game leaves out: it reads the hosted
 * server's error output to the end, and keeps a copy next to
 * coop-console.txt. It changes no class and no file of the game.
 */
public final class HostAgent {
    public static final String VERSION = "1.0.0";

    private static final String GAME_CLASS = "zombie.network.CoopMaster";
    private static final String SERVER_MAIN = "zombie.network.GameServer";
    private static final String OUT_NAME = "coop-server-stderr.txt";
    private static final String TIMES_NAME = "coop-server-stderr-times.txt";
    private static final long KEEP_PER_SERVER = 512L * 1024L;
    private static final long FRESH_FILE_ABOVE = 4L * 1024L * 1024L;
    private static final int GIVE_UP_AFTER_LOOKS = 60;
    private static final DateTimeFormatter STAMP = DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss.SSS");

    private static final AtomicBoolean STARTED = new AtomicBoolean();
    private static final Object FILE_LOCK = new Object();
    private static volatile String outDirOption;
    private static volatile boolean toldAboutGameClass;

    private HostAgent() {
    }

    public static void premain(String options, Instrumentation inst) {
        start("premain", options);
    }

    public static void agentmain(String options, Instrumentation inst) {
        start("agentmain", options);
    }

    private static void start(String how, String options) {
        try {
            if (!STARTED.compareAndSet(false, true)) {
                return;
            }
            String command = System.getProperty("sun.java.command", "");
            if (command.startsWith(SERVER_MAIN)) {
                return; // this is the hosted server itself: nothing to read here
            }
            if (options != null && options.startsWith("out=")) {
                outDirOption = options.substring(4);
            }
            final String mode = how;
            Thread watcher = new Thread(() -> watch(mode), "RVFriends host agent");
            watcher.setDaemon(true);
            watcher.setPriority(Thread.MIN_PRIORITY + 1);
            watcher.start();
        } catch (Throwable ignored) {
            // never disturb the game
        }
    }

    private static void watch(String mode) {
        Set<String> handled = new HashSet<>();
        java.util.Map<String, Integer> looks = new java.util.HashMap<>();
        while (true) {
            try {
                Thread.sleep(500L);
                Iterator<ProcessHandle> children = ProcessHandle.current().children().iterator();
                while (children.hasNext()) {
                    ProcessHandle child = children.next();
                    String key = child.pid() + "@" + child.info().startInstant().map(Object::toString).orElse("?");
                    if (handled.contains(key) || !child.isAlive()) {
                        continue;
                    }
                    Process server = hostedServer();
                    if (server != null && server.pid() == child.pid()) {
                        handled.add(key);
                        drain(server, mode);
                        continue;
                    }
                    int seen = looks.merge(key, 1, Integer::sum);
                    if (seen >= GIVE_UP_AFTER_LOOKS) {
                        handled.add(key); // some other child of the game: not ours to read
                        looks.remove(key);
                    }
                }
                if (handled.size() > 512) {
                    handled.clear();
                }
            } catch (InterruptedException e) {
                return;
            } catch (Throwable ignored) {
                // keep watching
            }
        }
    }

    /** The server process the game started, or null. Read from the game's CoopMaster. */
    private static Process hostedServer() {
        try {
            Class<?> master = Class.forName(GAME_CLASS, false, ClassLoader.getSystemClassLoader());
            Object instance = null;
            for (Field f : master.getDeclaredFields()) {
                if (Modifier.isStatic(f.getModifiers()) && f.getType() == master) {
                    f.setAccessible(true);
                    instance = f.get(null);
                    break;
                }
            }
            if (instance == null) {
                return null;
            }
            for (Field f : master.getDeclaredFields()) {
                if (!Modifier.isStatic(f.getModifiers()) && Process.class.isAssignableFrom(f.getType())) {
                    f.setAccessible(true);
                    return (Process) f.get(instance);
                }
            }
            tellOnce("the game's " + GAME_CLASS + " has no server process field any more; this agent needs an update");
        } catch (ClassNotFoundException e) {
            tellOnce(GAME_CLASS + " was not found; this agent needs an update");
        } catch (Throwable e) {
            tellOnce("could not look at " + GAME_CLASS + ": " + e);
        }
        return null;
    }

    private static void tellOnce(String text) {
        if (!toldAboutGameClass) {
            toldAboutGameClass = true;
            note(text);
        }
    }

    private static void drain(final Process server, final String mode) {
        final long pid = server.pid();
        Thread reader = new Thread(() -> {
            long total = 0;
            long kept = 0;
            String ending = "ended";
            note("server " + pid + ": reading its error output (agent " + VERSION + ", " + mode + ")");
            try {
                System.out.println("[RVFriends] Host agent " + VERSION + ": reading the hosted server's error output (process " + pid + ")");
            } catch (Throwable ignored) {
                // the game's own log is a nicety only
            }
            try {
                InputStream in = server.getErrorStream();
                byte[] buf = new byte[8192];
                int n;
                while ((n = in.read(buf)) != -1) {
                    if (n == 0) {
                        continue;
                    }
                    long room = KEEP_PER_SERVER - kept;
                    int keep = (int) Math.max(0L, Math.min(room, n));
                    chunk(pid, buf, keep, n, total);
                    kept += keep;
                    total += n;
                }
            } catch (Throwable e) {
                ending = "stopped (" + e + ")";
            }
            note("server " + pid + ": error output " + ending + " after " + total + " bytes" + (kept < total ? " (" + kept + " kept)" : ""));
        }, "RVFriends host agent: server " + pid);
        reader.setDaemon(true);
        reader.start();
    }

    // ---- the copy on disk ------------------------------------------------

    private static File outDir() {
        String option = outDirOption;
        if (option != null && !option.isEmpty()) {
            File dir = new File(option);
            if (dir.isDirectory() || dir.mkdirs()) {
                return dir;
            }
        }
        try {
            // next to coop-console.txt, wherever the game keeps it
            Class<?> fs = Class.forName("zombie.ZomboidFileSystem", false, ClassLoader.getSystemClassLoader());
            Object instance = fs.getField("instance").get(null);
            Method getCacheDir = fs.getMethod("getCacheDir");
            Object dir = getCacheDir.invoke(instance);
            if (dir instanceof String && new File((String) dir).isDirectory()) {
                return new File((String) dir);
            }
        } catch (Throwable ignored) {
            // fall through
        }
        File home = new File(System.getProperty("user.home", "."), "Zomboid");
        if (home.isDirectory()) {
            return home;
        }
        return new File(System.getProperty("java.io.tmpdir", "."));
    }

    private static void note(String text) {
        String line = "==== " + LocalDateTime.now().format(STAMP) + " " + text + System.lineSeparator();
        byte[] bytes = line.getBytes(StandardCharsets.UTF_8);
        append(OUT_NAME, bytes, bytes.length, true);
        append(TIMES_NAME, bytes, bytes.length, false);
    }

    private static void chunk(long pid, byte[] buf, int keep, int n, long before) {
        if (keep > 0) {
            append(OUT_NAME, buf, keep, false);
        }
        String line = LocalDateTime.now().format(STAMP) + " server " + pid + " +" + n + " bytes (from byte " + before + ")" + System.lineSeparator();
        byte[] bytes = line.getBytes(StandardCharsets.UTF_8);
        append(TIMES_NAME, bytes, bytes.length, false);
    }

    private static void append(String name, byte[] bytes, int length, boolean newLineFirst) {
        synchronized (FILE_LOCK) {
            try {
                File file = new File(outDir(), name);
                boolean fresh = file.length() > FRESH_FILE_ABOVE;
                try (OutputStream out = new FileOutputStream(file, !fresh)) {
                    if (newLineFirst && !fresh && file.length() > 0) {
                        out.write(System.lineSeparator().getBytes(StandardCharsets.UTF_8));
                    }
                    out.write(bytes, 0, length);
                }
            } catch (Throwable ignored) {
                // a copy that can't be written must not stop the reading
            }
        }
    }

    /** For a person: java -cp RVFriendsHostAgent.jar rvfriends.hostagent.HostAgent */
    public static void main(String[] args) {
        System.out.println("RV Friends host agent " + VERSION);
        System.out.println("Reads the error output of the server that Project Zomboid's Host starts,");
        System.out.println("so that the server can't stop on a full error pipe.");
        System.out.println("Use: -javaagent:RVFriendsHostAgent.jar on the game, not on the server.");
        Optional<String> command = ProcessHandle.current().info().command();
        System.out.println("This Java: " + command.orElse("?"));
    }
}
