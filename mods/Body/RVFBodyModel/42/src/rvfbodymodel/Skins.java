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

    /** Our picture for this body in the tone of the game's skin, or the game's skin when we have none. */
    static String forBody(String body, String gameSkin) {
        if (body == null || gameSkin == null) return gameSkin;
        return pictures.computeIfAbsent(body + '/' + gameSkin, key -> find(body, gameSkin));
    }

    private static String find(String body, String gameSkin) {
        Matcher tone = GAME_SKIN.matcher(gameSkin);
        if (!tone.matches()) return gameSkin;
        String ours = "RVF_" + body + '_' + tone.group(1);
        return new File(ZomboidFileSystem.instance.getString(FOLDER + ours + ".png")).isFile() ? ours : gameSkin;
    }
}
