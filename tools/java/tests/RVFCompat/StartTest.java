import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

import zombie.ZomboidFileSystem;
import zombie.modding.ActiveMods;
import zombie.network.GameServer;

/** One game start with ZombieBuddy: StartTest zomboid-folder default|server|client expected-mod-list */
public class StartTest {
    private static boolean failed;

    public static void main(String[] args) throws Exception {
        List<String> expected = Arrays.asList(args[2].split(","));
        ZomboidFileSystem files = ZomboidFileSystem.instance;
        files.setCacheDir(args[0]);
        files.init();
        if (args[1].equals("server")) {
            GameServer.server = true;
            GameServer.ServerMods.addAll(expected);
            files.loadMods(new ArrayList<>(expected));
            check("mods the server loads", files.getModIDs(), expected);
            check("default list", ActiveMods.getById("default").getMods(), List.of());
        } else {
            files.loadMods("default");
            check("mods the game loads", files.getModIDs(), expected);
            check("default list", ActiveMods.getById("default").getMods(), expected);
            check("a world with these mods needs no reload", !ActiveMods.requiresResetLua(ActiveMods.getById("default")), true);
            files.saveModsFile();
            files.loadMods("default");
            check("mods after a reload", files.getModIDs(), expected);
        }
        boolean wantsJava = !GameServer.server && expected.contains("ViewpointVisualFixes");
        check("Java part loaded", System.getProperty("fixture.loaded", "0"), wantsJava ? "1" : "0");
        System.exit(failed ? 1 : 0);
    }

    private static void check(String what, Object got, Object want) {
        boolean ok = want.equals(got);
        failed |= !ok;
        System.out.println((ok ? "ok    " : "FAIL  ") + what + (ok ? "" : ": " + got + ", expected " + want));
    }
}
