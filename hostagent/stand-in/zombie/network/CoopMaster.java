package zombie.network;

import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStreamReader;
import java.util.List;

/**
 * Stand-in for the game's class of the same name, for tools\check.ps1 -HostAgent.
 * It starts and reads its server the way the game does in 42.22.2: a ProcessBuilder with
 * nothing redirected, one thread that reads the server's standard output line by line, and
 * nobody who reads its standard error. The field names are the game's.
 */
public class CoopMaster {
    private Process serverProcess;
    private Thread serverThread;
    public static final CoopMaster instance = new CoopMaster();
    public volatile String lastLine = "";
    public volatile String lastStatus = "";

    private CoopMaster() {
    }

    public void launchServer(List<String> command) throws IOException {
        ProcessBuilder pb = new ProcessBuilder(command);
        this.serverProcess = pb.start();
        this.serverThread = new Thread(this::readServer);
        this.serverThread.setDaemon(true);
        this.serverThread.start();
    }

    private void readServer() {
        BufferedReader serverOutput = new BufferedReader(new InputStreamReader(this.serverProcess.getInputStream()));
        while (true) {
            try {
                this.serverProcess.exitValue();
                break;
            } catch (IllegalThreadStateException e) {
                String line = null;
                try {
                    line = serverOutput.readLine();
                } catch (IOException ex) {
                    // as the game does: carry on
                }
                if (line != null) {
                    this.lastLine = line;
                    if (line.startsWith("status@")) {
                        this.lastStatus = line;
                    }
                }
            }
        }
    }

    public boolean isRunning() {
        return this.serverThread != null && this.serverThread.isAlive();
    }

    public void abortServer() {
        this.serverProcess.destroy();
    }

    public long serverPid() {
        return this.serverProcess.pid();
    }
}
