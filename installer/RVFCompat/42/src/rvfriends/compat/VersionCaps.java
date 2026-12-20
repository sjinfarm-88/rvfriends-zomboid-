package rvfriends.compat;

import java.util.ArrayList;
import java.util.List;
import java.util.Set;

import me.zed_0xff.zombie_buddy.Loader;
import zombie.ZomboidFileSystem;
import zombie.core.Core;
import zombie.core.GameVersion;
import zombie.gameStates.ChooseGameInfo;
import zombie.network.GameServer;

/** Lets Viewpoint add-ons that stop at 42.22 load on 42.23; their code uses nothing 42.23 removed. */
public final class VersionCaps {
    static final Set<String> MOD_IDS = Set.of("ViewpointVisualFixes");

    private static volatile boolean on;
    private static boolean javaLoaded;
    private static final List<String> lifted = new ArrayList<>();

    static void switchOn() {
        on = true;
    }

    public static boolean available(Object modObject, boolean available) {
        if (available || !on) return available;
        try {
            ChooseGameInfo.Mod mod = (ChooseGameInfo.Mod) modObject;
            String id = mod.getId();
            if (!MOD_IDS.contains(id) || !onlyTheOldLimit(mod)) return false;
            for (String required : mod.getRequire() == null ? List.<String>of() : mod.getRequire()) {
                if (ChooseGameInfo.getAvailableModDetails(required.trim()) == null) return false;
            }
            synchronized (lifted) {
                if (!lifted.contains(id)) {
                    lifted.add(id);
                    System.out.println(CallSiteFixes.TAG + "loading " + id + " on " + Core.getInstance().getGameVersion()
                        + " although it says it stops at " + mod.getVersionMax());
                }
            }
            return true;
        } catch (Throwable t) {
            on = false;
            System.out.println(CallSiteFixes.TAG + "version limits stay as the game sets them: " + t);
            return false;
        }
    }

    private static boolean onlyTheOldLimit(ChooseGameInfo.Mod mod) {
        GameVersion game = Core.getInstance().getGameVersion();
        GameVersion min = mod.getVersionMin();
        GameVersion max = mod.getVersionMax();
        if (min != null && min.isGreaterThan(game)) return false;
        return max != null && max.getMajor() == 42 && (max.getMinor() == 21 || max.getMinor() == 22)
            && game.getMajor() == 42 && game.getMinor() == 23;
    }

    /** The first pass of a game start picked its Java mods before this add-on was loaded, so theirs are loaded here. */
    public static void beforeFirstModLoads() {
        if (!on || javaLoaded || GameServer.server) return;
        javaLoaded = true;
        List<String> loading = ZomboidFileSystem.instance.getModIDs();
        List<String> ids = new ArrayList<>();
        for (String id : MOD_IDS) {
            if (loading.contains(id) && ChooseGameInfo.getAvailableModDetails(id) != null) ids.add(id);
        }
        if (ids.isEmpty()) return;
        try {
            Loader.loadMods(ids);
        } catch (Throwable t) {
            System.out.println(CallSiteFixes.TAG + "could not load the Java part of " + ids + ": " + t);
        }
    }

    private VersionCaps() {}
}
