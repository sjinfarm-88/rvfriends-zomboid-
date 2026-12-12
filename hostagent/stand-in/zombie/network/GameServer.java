package zombie.network;

/**
 * Stand-in for the hosted server, for tools\check.ps1 -HostAgent.
 * It first writes some start-up text to its standard error (the real one gets Java's own warnings
 * there). Then, for every "download", it says on its standard output how far it is, and writes
 * the two lines that Steam prints for a download to both outputs. The game reads the standard
 * output only, so the standard error fills up.
 *
 * Arguments: downloads, bytes of start-up text, pause in ms inside each download.
 */
public class GameServer {
    public static void main(String[] args) throws Exception {
        int downloads = Integer.parseInt(args[0]);
        int startBytes = Integer.parseInt(args[1]);
        int pause = args.length > 2 ? Integer.parseInt(args[2]) : 0;
        StringBuilder start = new StringBuilder();
        while (start.length() < startBytes) {
            start.append("WARNING: a line of start-up text on the real error output\r\n");
        }
        start.setLength(startBytes);
        System.err.print(start);
        System.err.flush();
        System.out.println("status@Downloaded 0 of " + downloads);
        for (int i = 1; i <= downloads; i++) {
            System.out.println("src\\clientdll\\contentupdatecontext.cpp (2094) : Staging library folder not found");
            System.err.print("src\\clientdll\\contentupdatecontext.cpp (2094) : Staging library folder not found\r\n");
            System.err.flush();
            if (pause > 0) {
                Thread.sleep(pause);
            }
            System.out.println("src\\clientdll\\contentupdatecontext.cpp (2095) : Install library folder not found");
            System.err.print("src\\clientdll\\contentupdatecontext.cpp (2095) : Install library folder not found\r\n");
            System.err.flush();
            System.out.println("status@Downloaded " + i + " of " + downloads);
        }
        // A server that is handed the add-on too (through a variable it takes over from the game)
        // must leave it idle: say how many of the add-on's threads run in this program.
        int agentThreads = 0;
        for (Thread t : Thread.getAllStackTraces().keySet()) {
            if (t.getName().startsWith("RVFriends host agent")) {
                agentThreads++;
            }
        }
        System.out.println("status@Done agent-threads=" + agentThreads);
    }
}
