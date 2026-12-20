package rvfbodymodel;

import java.lang.reflect.Field;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import org.lwjgl.util.vector.Matrix4f;
import zombie.characters.IsoGameCharacter;
import zombie.characters.IsoPlayer;
import zombie.core.skinnedmodel.animation.AnimationPlayer;

public final class Heights {
    public static final float MIN = 0.90f, MAX = 1.12f;
    private static final Map<String, Float> byPlayer = new ConcurrentHashMap<>();
    private static final Map<AnimationPlayer, Float> bySkeleton = new ConcurrentHashMap<>();
    private static Field modelTransforms;
    private static boolean broken;

    private Heights() {
    }

    public static float set(String username, float height) {
        String name = username == null ? "" : username;
        float h = Math.max(MIN, Math.min(MAX, height));
        if (Float.isNaN(h) || Math.abs(h - 1f) < 0.001f) {
            byPlayer.remove(name);
            return 1f;
        }
        byPlayer.put(name, h);
        return h;
    }

    public static float get(String username) {
        Float h = byPlayer.get(username == null ? "" : username);
        return h == null ? 1f : h;
    }

    public static void note(AnimationPlayer skeleton, IsoGameCharacter chr) {
        if (byPlayer.isEmpty() && bySkeleton.isEmpty()) return;
        Float h = null;
        if (chr instanceof IsoPlayer player && !player.isAnimal()) {
            String name = player.getUsername();
            h = byPlayer.get(name == null ? "" : name);
        }
        if (h == null) bySkeleton.remove(skeleton);
        else bySkeleton.put(skeleton, h);
    }

    public static void preview(AnimationPlayer skeleton, float height) {
        if (skeleton == null) return;
        float h = Math.max(MIN, Math.min(MAX, height));
        if (Float.isNaN(h) || Math.abs(h - 1f) < 0.001f) bySkeleton.remove(skeleton);
        else bySkeleton.put(skeleton, h);
    }

    public static void apply(AnimationPlayer skeleton) {
        if (broken || bySkeleton.isEmpty()) return;
        Float h = bySkeleton.get(skeleton);
        if (h == null) return;
        try {
            if (modelTransforms == null) {
                modelTransforms = AnimationPlayer.class.getDeclaredField("modelTransforms");
                modelTransforms.setAccessible(true);
            }
            Matrix4f[] bones = (Matrix4f[]) modelTransforms.get(skeleton);
            if (bones == null) return;
            float s = h;
            for (Matrix4f m : bones) {
                m.m00 *= s; m.m01 *= s; m.m02 *= s; m.m03 *= s;
                m.m10 *= s; m.m11 *= s; m.m12 *= s; m.m13 *= s;
                m.m20 *= s; m.m21 *= s; m.m22 *= s; m.m23 *= s;
            }
        } catch (ReflectiveOperationException | RuntimeException e) {
            broken = true;
            System.out.println("[RVFBodyModel] heights off: " + e);
        }
    }
}
