package rvfbodymodel;

import java.util.Map;
import org.lwjgl.util.vector.Matrix4f;
import zombie.core.skinnedmodel.animation.AnimationPlayer;
import zombie.core.skinnedmodel.model.Model;
import zombie.core.skinnedmodel.model.SkinningData;

public final class Girth {
    public static final Map<String, Map<String, Float>> BY_BUILD = Map.of(
        "Heavy", sides(Map.of("Bip01_Pelvis", 1.15f, "Bip01_Spine", 1.18f, "Bip01_Spine1", 1.12f, "Bip01_Neck", 1.08f),
            Map.of("Thigh", 1.12f, "Calf", 1.06f, "UpperArm", 1.10f, "Forearm", 1.05f)),
        "Athletic", sides(Map.of("Bip01_Pelvis", 1.04f, "Bip01_Spine", 1.04f, "Bip01_Spine1", 1.10f, "Bip01_Neck", 1.08f),
            Map.of("Thigh", 1.07f, "Calf", 1.06f, "UpperArm", 1.12f, "Forearm", 1.07f)));

    private static final Matrix4f scaled = new Matrix4f();
    private static final Matrix4f girth = new Matrix4f();

    private Girth() {
    }

    public static Map<String, Float> forBody(String body) {
        int cut = body.indexOf('_');
        String build = cut < 0 ? body : body.substring(cut + 1);
        for (Map.Entry<String, Map<String, Float>> e : BY_BUILD.entrySet()) {
            if (e.getKey().equalsIgnoreCase(build)) return e.getValue();
        }
        return null;
    }

    public static void apply(AnimationPlayer player, SkinningData skinnedTo, Matrix4f[] out) {
        if (player == null || skinnedTo == null || out == null || skinnedTo.boneOffset == null) return;
        Model model = player.getModel();
        Map<String, Float> profile = model == null ? null : Bodies.girthOf(model);
        SkinningData own = player.getSkinningData();
        if (profile == null || own == null) return;
        synchronized (girth) {
            for (Map.Entry<String, Float> e : profile.entrySet()) {
                Integer from = own.boneIndices.get(e.getKey());
                Integer to = skinnedTo.boneIndices.get(e.getKey());
                if (from == null || to == null || from >= player.getModelTransformsCount() || to >= out.length) continue;
                Matrix4f offset = skinnedTo.boneOffset.get(to);
                if (offset == null) continue;
                float f = e.getValue();
                girth.setIdentity();
                girth.m11 = f;
                girth.m22 = f;
                Matrix4f.mul(offset, girth, scaled);
                Matrix4f.mul(scaled, player.getModelTransformAt(from), out[to]);
            }
        }
    }

    private static Map<String, Float> sides(Map<String, Float> centre, Map<String, Float> limbs) {
        java.util.HashMap<String, Float> all = new java.util.HashMap<>(centre);
        limbs.forEach((bone, f) -> {
            all.put("Bip01_L_" + bone, f);
            all.put("Bip01_R_" + bone, f);
        });
        return Map.copyOf(all);
    }
}
