package rvfbodymodel;

import zombie.core.skinnedmodel.population.HairStyle;
import zombie.core.skinnedmodel.population.HairStyles;

/** Long hair hangs from our head at its own length and keeps its own bones; with our skin's it spread over the arms like a cape. */
final class Hair {
    /** Set among the hidden parts of a mesh tag; the parts themselves use the low 16 bits. */
    static final int HAIR = 1 << 16;

    private Hair() {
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
        HardItem.stiffen(body, p, g, loose);
    }
}
