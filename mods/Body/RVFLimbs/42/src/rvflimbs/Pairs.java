package rvflimbs;

import java.nio.FloatBuffer;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import org.lwjgl.util.vector.Matrix4f;
import zombie.core.skinnedmodel.animation.AnimationPlayer;
import zombie.core.skinnedmodel.model.ModelInstance;
import zombie.core.skinnedmodel.model.SkinningBone;
import zombie.core.skinnedmodel.model.SkinningData;
import zombie.core.skinnedmodel.visual.ItemVisual;
import zombie.scripting.objects.Item;
import zombie.scripting.objects.ItemBodyLocation;

/** Gloves and shoes are one item and one model for both sides: the half on a lost limb is folded away inside the stump. */
public final class Pairs {
    private static final int FLOATS = 16;

    enum Pair {
        GLOVES("Arm", "UpperArm", "Forearm"), SHOES("Leg", "Thigh", "Calf"), NONE(null, null, null);

        final String limb, upper, lower;

        Pair(String limb, String upper, String lower) {
            this.limb = limb;
            this.upper = upper;
            this.lower = lower;
        }
    }

    private static final Map<String, Pair> pairs = new ConcurrentHashMap<>();

    private Pairs() {
    }

    public static void fold(ModelInstance piece, FloatBuffer palette) {
        ItemVisual visual = piece == null ? null : piece.getItemVisual();
        if (visual == null || palette == null || piece.model == null || piece.model.isStatic) return;
        Pair pair = pairOf(visual);
        if (pair == Pair.NONE || !(piece.model.tag instanceof SkinningData bones) || piece.animPlayer == null || !piece.animPlayer.isReady()) return;
        for (String side : new String[] { "L", "R" }) {
            Lost.Cut cut = Lost.cut(piece.matrixModel, pair.limb, "_" + side);
            if (cut == Lost.Cut.NONE && pair == Pair.SHOES && Lost.footUnderSkirt(piece.matrixModel, "_" + side)) cut = Lost.Cut.LOW;
            if (cut != Lost.Cut.NONE) foldBelow("Bip01_" + side + "_" + (cut == Lost.Cut.HIGH ? pair.upper : pair.lower), bones, piece.animPlayer, palette);
        }
    }

    static boolean isPair(ItemVisual visual) {
        return pairOf(visual) != Pair.NONE;
    }

    private static Pair pairOf(ItemVisual visual) {
        String type = visual.getItemType();
        if (type == null) return Pair.NONE;
        Pair known = pairs.get(type);
        if (known != null) return known;
        Item script = visual.getScriptItem();
        if (script == null) return Pair.NONE;
        ItemBodyLocation place = script.getBodyLocation();
        Pair pair = place == null ? Pair.NONE : place.equals(ItemBodyLocation.HANDS) ? Pair.GLOVES : place.equals(ItemBodyLocation.SHOES) ? Pair.SHOES : Pair.NONE;
        pairs.put(type, pair);
        return pair;
    }

    private static void foldBelow(String jointName, SkinningData bones, AnimationPlayer skeleton, FloatBuffer palette) {
        SkinningData own = skeleton.getSkinningData();
        int joint = skeleton.getSkinningBoneIndex(jointName, -1);
        if (own == null || joint < 0 || bones.boneIndices == null) return;
        Matrix4f at = skeleton.getModelTransformAt(joint);
        for (Map.Entry<String, Integer> bone : bones.boneIndices.entrySet()) {
            int first = bone.getValue() * FLOATS;
            if (first < 0 || first + FLOATS > palette.limit() || !isBelow(joint, own.getBone(bone.getKey()))) continue;
            for (int k = 0; k < FLOATS; k++) palette.put(first + k, 0);
            palette.put(first + 3, at.m03).put(first + 7, at.m13).put(first + 11, at.m23).put(first + 15, 1);
        }
    }

    private static boolean isBelow(int joint, SkinningBone bone) {
        for (SkinningBone b = bone; b != null; b = b.parent) if (b.index == joint) return true;
        return false;
    }
}
