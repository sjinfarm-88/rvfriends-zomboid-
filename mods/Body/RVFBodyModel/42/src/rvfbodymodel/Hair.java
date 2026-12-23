package rvfbodymodel;

import java.util.HashMap;
import java.util.Locale;
import java.util.Map;
import zombie.core.skinnedmodel.population.HairStyle;
import zombie.core.skinnedmodel.population.HairStyles;
import zombie.core.skinnedmodel.visual.BaseVisual;
import zombie.core.skinnedmodel.visual.HumanVisual;

/** Long hair rides on the skull, falls straight below it at its own length and keeps its own bones; with our skin's it spread over the arms like a cape. */
final class Hair {
    static final int HAIR = 1 << 16;
    static final int OWN = 1 << 17;

    private static final float SKULL_ENDS_ABOVE_JOINT = 0.03f;

    private static final String OWN_STYLE = "RVFHair_";

    private static final Map<String, String> ON_THE_GAMES_BODY = pairs(
        "Loose Long2", "LooseHat HatLong", "Temple LongBraids", "TempleHat HatLongBraided", "Archer LongBraids02", "ArcherHat HatLongBraided",
        "Tail PonyTail", "LowTail PonyTail", "LowTailHat PonyTail", "Plait PonyTailBraids", "PlaitHat PonyTailBraids",
        "Crown Bun", "CrownHat PonyTail", "Short RightParting", "ShortHat Hat");

    private Hair() {
    }

    static boolean wearsOwn(BaseVisual visual) {
        return visual instanceof HumanVisual human && human.getHairModel() != null && human.getHairModel().startsWith(OWN_STYLE);
    }

    static boolean isOwn(String meshName) {
        return meshName != null && Masks.normal(meshName).contains("/rvfhair/");
    }

    static boolean isHair(String meshName) {
        HairStyles styles = HairStyles.instance;
        if (meshName == null || styles == null) return false;
        String name = Masks.normal(meshName);
        for (HairStyle s : styles.femaleStyles) if (s.model != null && Masks.normal(s.model).equals(name)) return true;
        for (HairStyle s : styles.maleStyles) if (s.model != null && Masks.normal(s.model).equals(name)) return true;
        return false;
    }

    private static Map<String, String> pairs(String... lines) {
        Map<String, String> out = new HashMap<>();
        for (String line : lines) out.put((OWN_STYLE + line.substring(0, line.indexOf(' '))).toLowerCase(Locale.ROOT), line.substring(line.indexOf(' ') + 1));
        return out;
    }

    /** Our hair is made for our heads. Somebody with the game's body shows the game's style that comes closest; null where nothing changes. */
    static HairStyle onTheGamesBody(String meshName) {
        if (!isOwn(meshName) || HairStyles.instance == null) return null;
        String mesh = Masks.normal(meshName), game = ON_THE_GAMES_BODY.get(mesh.substring(mesh.lastIndexOf('/') + 1));
        return game == null ? null : HairStyles.instance.FindFemaleStyle(game);
    }

    static void hang(Garments.Body body, float[] p, float[] g, float[] profile) {
        int nb = body.bones.length, head = body.indexOf(Garments.HEAD);
        boolean[] loose = new boolean[p.length / 3];
        for (int v = 0; v < loose.length; v++) loose[v] = head < 0 || profile[v * nb + head] < Garments.WHOLE;
        double[] whole = HardItem.stiffen(body, p, g, loose);
        float[] bind = body.bindOf(Garments.HEAD);
        if (bind == null) return;
        float free = bind[7] + SKULL_ENDS_ABOVE_JOINT;
        for (int v = 0; v < loose.length; v++) {
            float below = free - p[v * 3 + 1];
            if (below <= 0f) continue;
            Affine.apply(whole, 0, p[v * 3], free, p[v * 3 + 2], g, v * 3);
            g[v * 3 + 1] -= below;
        }
    }
}
