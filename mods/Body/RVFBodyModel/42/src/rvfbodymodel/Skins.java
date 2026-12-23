package rvfbodymodel;

import java.io.File;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import zombie.ZomboidFileSystem;

/** Skin pictures made for our bodies. The game's own skin number picks the tone, so saves and servers keep the game's names. */
final class Skins {
    private static final Pattern GAME_SKIN = Pattern.compile("(?:Fem|M)aleBody0([1-5])a?");
    private static final String FOLDER = "media/textures/Body/";
    private static final Map<String, String> pictures = new ConcurrentHashMap<>();

    private Skins() {
    }

    /** Our picture for this body in its elven tone or that of the game's skin, or the game's skin when we have none. */
    static String forBody(String body, String gameSkin, String elvenTone) {
        if (gameSkin == null) return null;
        return pictures.computeIfAbsent(body + '/' + gameSkin + '/' + elvenTone, key -> find(body, gameSkin, elvenTone));
    }

    private static String find(String body, String gameSkin, String elvenTone) {
        Matcher tone = GAME_SKIN.matcher(gameSkin);
        if (!tone.matches()) return gameSkin;
        String ours = "RVF_" + body + '_';
        if (elvenTone != null && there(ours + elvenTone)) return ours + elvenTone;
        return there(ours + tone.group(1)) ? ours + tone.group(1) : gameSkin;
    }

    private static boolean there(String picture) {
        return new File(ZomboidFileSystem.instance.getString(FOLDER + picture + ".png")).isFile();
    }
}
