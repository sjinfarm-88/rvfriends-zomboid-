package rvfbodymodel;

import zombie.core.skinnedmodel.population.HairStyle;
import zombie.core.skinnedmodel.population.HairStyles;
import zombie.core.skinnedmodel.visual.BaseVisual;
import zombie.core.skinnedmodel.visual.HumanVisual;

/** Long hair rides on the skull, falls straight below it at its own length and keeps its own bones; with our skin's it spread over the arms like a cape. */
final class Hair {
    /** Set among the hidden parts of a mesh tag; the parts themselves use the low 16 bits. */
    static final int HAIR = 1 << 16;
    static final int OWN = 1 << 17;

    private static final float SKULL_ENDS_ABOVE_JOINT = 0.03f;

    private static final String OWN_STYLE = "RVFHair_";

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
