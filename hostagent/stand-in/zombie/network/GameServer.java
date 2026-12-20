package zombie.network;

/** Stand-in for the hosted server: start-up text to standard error, then for every "download" the two lines
 *  Steam prints, to both outputs. Arguments: downloads, bytes of start-up text, pause in ms per download. */
public class GameServer {
    private static final int STAYS_UP_AFTER_DONE_MS = 500;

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
        int agentThreads = 0;
        for (Thread t : Thread.getAllStackTraces().keySet()) {
            if (t.getName().startsWith("RVFriends host agent")) {
                agentThreads++;
            }
        }
        System.out.println("status@Done agent-threads=" + agentThreads);
        System.out.flush();
        Thread.sleep(STAYS_UP_AFTER_DONE_MS);
    }
}
