package rvfriends.scriptfiles;

import java.io.BufferedReader;
import java.io.File;
import java.io.FileInputStream;
import java.io.IOException;
import java.io.InputStreamReader;
import java.lang.reflect.Field;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Locale;
import java.util.Set;

import zombie.ZomboidFileSystem;
import zombie.gameStates.ChooseGameInfo;
import zombie.scripting.ScriptLoadMode;
import zombie.scripting.ScriptManager;
import zombie.scripting.ScriptParser;

/** Two mods that ship a script file at the same path: the game reads only the later one. After it reads a group
 *  member's file, this reads the other active members' hidden copies too, under their own mod id. */
public final class HiddenFiles {
    record Group(Set<String> mods, Set<String> paths) {}

    static final List<Group> GROUPS = List.of(
        new Group(
            Set.of("LNB42", "NWMF1"),
            Set.of(
                "media/scripts/generated/ln_items.txt",
                "media/scripts/generated/ln_models.txt",
                "media/scripts/generated/recipes/ln_recipes.txt")),
        new Group(
            Set.of("82jeepJ10", "84jeepXJ"),
            Set.of("media/scripts/vehicles/template_jp82_sparetires.txt")));

    private HiddenFiles() {}

    public static void afterFile(ScriptLoadMode loadMode, String fileName) {
        try {
            if (fileName == null) return;
            String path = fileName.replace('\\', '/').toLowerCase(Locale.ENGLISH);
            String winner = ScriptManager.getCurrentLoadFileMod();
            for (Group group : GROUPS) {
                if (!group.paths().contains(path) || !group.mods().contains(winner)) continue;
                List<String> active = ZomboidFileSystem.instance.getModIDs();
                for (String mod : group.mods()) {
                    if (mod.equals(winner) || !active.contains(mod)) continue;
                    File copy = ownCopy(mod, path);
                    if (copy != null) read(loadMode, mod, copy, path, winner);
                }
            }
        } catch (Throwable problem) {
            say("could not read a hidden copy of " + fileName + ": " + problem);
        }
    }

    static File ownCopy(String mod, String path) {
        ChooseGameInfo.Mod details = ChooseGameInfo.getAvailableModDetails(mod);
        if (details == null) return null;
        for (String folder : new String[] {details.getVersionDir(), details.getCommonDir()}) {
            File found = folder == null ? null : findIgnoringCase(new File(folder), path.split("/"));
            if (found != null) return found;
        }
        return null;
    }

    static File findIgnoringCase(File folder, String[] parts) {
        File here = folder;
        for (String part : parts) {
            File[] children = here.listFiles();
            if (children == null) return null;
            File next = null;
            for (File child : children) {
                if (child.getName().equalsIgnoreCase(part)) next = child;
            }
            if (next == null) return null;
            here = next;
        }
        return here.isFile() ? here : null;
    }

    static void read(ScriptLoadMode loadMode, String mod, File copy, String path, String winner) throws Exception {
        String text = ScriptParser.stripComments(contents(copy));
        Field modField = field("currentLoadFileMod");
        Field absPathField = field("currentLoadFileAbsPath");
        Field nameField = field("currentLoadFileName");
        ScriptManager manager = ScriptManager.instance;
        Object oldMod = modField.get(null), oldAbsPath = absPathField.get(null), oldName = nameField.get(null);
        String oldFileName = manager.currentFileName;
        try {
            modField.set(null, mod);
            absPathField.set(null, copy.getAbsolutePath());
            nameField.set(null, copy.getName());
            manager.currentFileName = path;
            manager.ParseScript(loadMode, text);
        } finally {
            modField.set(null, oldMod);
            absPathField.set(null, oldAbsPath);
            nameField.set(null, oldName);
            manager.currentFileName = oldFileName;
        }
        say("read " + mod + "'s own " + path + " (" + winner + " has a file of the same name)");
    }

    static String contents(File file) throws IOException {
        StringBuilder text = new StringBuilder();
        try (BufferedReader reader = new BufferedReader(new InputStreamReader(new FileInputStream(file), StandardCharsets.UTF_8))) {
            for (String line = reader.readLine(); line != null; line = reader.readLine()) text.append(line).append('\n');
        }
        return text.toString();
    }

    static Field field(String name) throws NoSuchFieldException {
        Field field = ScriptManager.class.getDeclaredField(name);
        field.setAccessible(true);
        return field;
    }

    static void say(String message) {
        System.out.println("[RVFScriptFiles] " + message);
    }
}
