package rvfriends.compat;

import java.io.File;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;

import me.zed_0xff.zombie_buddy.Loader;
import zombie.ZomboidFileSystem;
import zombie.core.Core;
import zombie.core.GameVersion;
import zombie.gameStates.ChooseGameInfo;
import zombie.modding.ActiveMods;
import zombie.modding.ActiveModsFile;
import zombie.network.GameClient;
import zombie.network.GameServer;

/** Lets Viewpoint add-ons that stop at 42.22 load on 42.23; their code uses nothing 42.23 removed. */
public final class VersionCaps {
    static final Set<String> MOD_IDS = Set.of("ViewpointVisualFixes");

    private static volatile boolean on;
    private static boolean javaLoaded;
    private static final List<String> lifted = new ArrayList<>();

    static void switchOn() {
        on = true;
        putBackOnDefaultList();
    }

    /** At game start the "default" list was cut down to allowed mods before this add-on was loaded. */
    private static void putBackOnDefaultList() {
        if (GameServer.server || GameClient.client) return;
        try {
            ActiveMods saved = new ActiveMods("saved");
            String file = Core.getMyDocumentFolder() + File.separator + "mods" + File.separator + "default.txt";
            if (!new ActiveModsFile().read(file, saved)) return;
            ActiveMods current = ActiveMods.getById("default");
            boolean isLoading = !ActiveMods.requiresResetLua(current);
            boolean changed = false;
            for (String id : saved.getMods()) {
                if (!MOD_IDS.contains(id) || current.getMods().contains(id)) continue;
                ChooseGameInfo.Mod mod = ChooseGameInfo.getModDetails(id);
                if (mod == null || !available(mod, mod.isAvailable())) continue;
                current.getMods().add(placeOf(id, saved.getMods(), current.getMods()), id);
                changed = true;
            }
            if (changed && isLoading) ActiveMods.setLoadedMods(current);
        } catch (Throwable t) {
            System.out.println(CallSiteFixes.TAG + "could not put " + MOD_IDS + " back on the mod list: " + t);
        }
    }

    private static int placeOf(String id, List<String> saved, List<String> current) {
        for (int i = saved.indexOf(id) - 1; i >= 0; i--) {
            int before = current.indexOf(saved.get(i));
            if (before >= 0) return before + 1;
        }
        return 0;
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
