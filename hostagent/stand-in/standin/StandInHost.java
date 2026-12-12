package standin;

import java.util.ArrayList;
import java.util.List;
import zombie.network.CoopMaster;

/**
 * Stand-in for the game with its Host button pressed, for tools\check.ps1 -HostAgent.
 * It hosts through the stand-in CoopMaster and says whether the server got through.
 *
 * Arguments: downloads, bytes of start-up text, seconds to wait, how many times to host,
 * pause in ms inside each download.
 */
public class StandInHost {
    public static void main(String[] args) throws Exception {
        int downloads = Integer.parseInt(args[0]);
        int startBytes = Integer.parseInt(args[1]);
        int waitSeconds = Integer.parseInt(args[2]);
        int times = args.length > 3 ? Integer.parseInt(args[3]) : 1;
        int pause = args.length > 4 ? Integer.parseInt(args[4]) : 0;
        System.out.println("GAME pid " + ProcessHandle.current().pid());
        for (int t = 1; t <= times; t++) {
            List<String> command = new ArrayList<>();
            command.add(System.getProperty("java.home") + "/bin/java");
            command.add("-Djava.class.path=" + System.getProperty("java.class.path"));
            command.add("zombie.network.GameServer");
            command.add(String.valueOf(downloads));
            command.add(String.valueOf(startBytes));
            command.add(String.valueOf(pause));
            CoopMaster.instance.launchServer(command);
            System.out.println("HOST " + t + " server pid " + CoopMaster.instance.serverPid());
            long end = System.currentTimeMillis() + waitSeconds * 1000L;
            while (CoopMaster.instance.isRunning() && System.currentTimeMillis() < end) {
                Thread.sleep(100);
            }
            if (CoopMaster.instance.isRunning()) {
                System.out.println("RESULT " + t + " stuck last=" + CoopMaster.instance.lastStatus + " line=" + CoopMaster.instance.lastLine);
                CoopMaster.instance.abortServer();
                Thread.sleep(500);
            } else {
                System.out.println("RESULT " + t + " finished last=" + CoopMaster.instance.lastStatus);
            }
        }
        int agentThreads = 0;
        for (Thread t : Thread.getAllStackTraces().keySet()) {
            if (t.getName().equals("RVFriends host agent")) {
                agentThreads++;
            }
        }
        System.out.println("GAME agent-threads=" + agentThreads);
    }
}
