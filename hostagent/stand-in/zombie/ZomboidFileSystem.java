package zombie;

/** Stand-in for the game's class: the agent asks it where coop-console.txt lives. */
public class ZomboidFileSystem {
    public static final ZomboidFileSystem instance = new ZomboidFileSystem();

    public String getCacheDir() {
        return System.getProperty("standin.cachedir");
    }
}
