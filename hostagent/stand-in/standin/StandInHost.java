package standin;

import java.io.File;
import java.lang.management.ManagementFactory;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.StandardOpenOption;
import java.util.ArrayList;
import java.util.List;
import zombie.network.CoopMaster;

/** Stand-in for the game with Host pressed (check.ps1 -HostAgent, -HostStart); hosts through CoopMaster. */
public class StandInHost {
    public static void main(String[] args) throws Exception {
        // Arguments: downloads, bytes of start-up text, seconds to wait, times to host, pause in ms per download,
        // and (optional) a file to wait for before hosting. With no arguments: from the property standin.args.
        String given = String.join(" ", args);
        if (args.length == 0 && System.getProperty("standin.args") != null) {
            args = System.getProperty("standin.args").trim().split("\\s+");
        }
        int downloads = Integer.parseInt(args[0]);
        int startBytes = Integer.parseInt(args[1]);
        int waitSeconds = Integer.parseInt(args[2]);
        int times = args.length > 3 ? Integer.parseInt(args[3]) : 1;
        int pause = args.length > 4 ? Integer.parseInt(args[4]) : 0;
        String waitFor = args.length > 5 ? args[5] : "";
        say("GAME pid " + ProcessHandle.current().pid());
        say("GAME sun.java.command=" + System.getProperty("sun.java.command", "(not set)"));
        say("GAME java-options=" + String.join(" | ", ManagementFactory.getRuntimeMXBean().getInputArguments()));
        say("GAME arguments=" + given);
        mark("game-pid.txt", String.valueOf(ProcessHandle.current().pid()));
        if (!waitFor.isEmpty()) {
            File go = new File(waitFor);
            long until = System.currentTimeMillis() + 90000L;
            while (!go.exists() && System.currentTimeMillis() < until) {
                Thread.sleep(100);
            }
            say("GAME " + (go.exists() ? "Host was pressed" : "nobody pressed Host"));
        }
        for (int t = 1; t <= times; t++) {
            List<String> command = new ArrayList<>();
            command.add(System.getProperty("java.home") + "/bin/java");
            command.add("-Djava.class.path=" + System.getProperty("java.class.path"));
            command.add("zombie.network.GameServer");
            command.add(String.valueOf(downloads));
            command.add(String.valueOf(startBytes));
            command.add(String.valueOf(pause));
            CoopMaster.instance.launchServer(command);
            say("HOST " + t + " server pid " + CoopMaster.instance.serverPid());
            mark("hosting-" + t + ".txt", String.valueOf(CoopMaster.instance.serverPid()));
            long end = System.currentTimeMillis() + waitSeconds * 1000L;
            while (CoopMaster.instance.isRunning() && System.currentTimeMillis() < end) {
                Thread.sleep(100);
            }
            if (CoopMaster.instance.isRunning()) {
                say("RESULT " + t + " stuck last=" + CoopMaster.instance.lastStatus + " line=" + CoopMaster.instance.lastLine);
                CoopMaster.instance.abortServer();
                Thread.sleep(500);
            } else {
                say("RESULT " + t + " finished last=" + CoopMaster.instance.lastStatus);
            }
        }
        // A game that ends takes the add-on's threads with it, so stay until the add-on has written down all it read
        // (a real game stays open anyway).
        long stayedFrom = System.currentTimeMillis();
        while (readersAtWork() > 0 && System.currentTimeMillis() - stayedFrom < 30000L) {
            Thread.sleep(20);
        }
        say("GAME add-on readers still at work=" + readersAtWork() + " (stayed " + (System.currentTimeMillis() - stayedFrom) + " ms for them)");
        int agentThreads = 0;
        for (Thread t : Thread.getAllStackTraces().keySet()) {
            if (t.getName().equals("RVFriends host agent")) {
                agentThreads++;
            }
        }
        say("GAME agent-threads=" + agentThreads);
        System.out.flush();
        mark("game-done.txt", "done");
    }

    private static int readersAtWork() {
        int readers = 0;
        for (Thread t : Thread.getAllStackTraces().keySet()) {
            if (t.isAlive() && t.getName().startsWith("RVFriends host agent: server ")) {
                readers++;
            }
        }
        return readers;
    }

    private static void say(String line) {
        System.out.println(line);
        try {
            String dir = System.getProperty("standin.cachedir");
            if (dir != null) {
                Files.write(new File(dir, "game-says.txt").toPath(), (line + "\r\n").getBytes(StandardCharsets.US_ASCII),
                        StandardOpenOption.CREATE, StandardOpenOption.APPEND);
            }
        } catch (Exception e) {
        }
    }

    private static void mark(String name, String text) {
        try {
            String dir = System.getProperty("standin.cachedir");
            if (dir != null) {
                Files.write(new File(dir, name).toPath(), text.getBytes(StandardCharsets.US_ASCII));
            }
        } catch (Exception e) {
        }
    }
}
