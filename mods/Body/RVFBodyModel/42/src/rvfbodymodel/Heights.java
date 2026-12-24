package rvfbodymodel;

import java.lang.reflect.Field;
import java.util.Collections;
import java.util.Map;
import java.util.Set;
import java.util.WeakHashMap;
import java.util.concurrent.ConcurrentHashMap;
import org.lwjgl.util.vector.Matrix4f;
import zombie.characters.IsoGameCharacter;
import zombie.characters.IsoPlayer;
import zombie.core.skinnedmodel.advancedanimation.AnimatedModel;
import zombie.core.skinnedmodel.animation.AnimationPlayer;

public final class Heights {
    public static final float MIN = 0.90f, MAX = 1.12f;
    private static final Map<String, Float> byPlayer = new ConcurrentHashMap<>();
    private static final Map<AnimationPlayer, Float> bySkeleton = new ConcurrentHashMap<>();
    private static final Map<AnimatedModel, Float> byPreview = Collections.synchronizedMap(new WeakHashMap<>());
    private static final Set<AnimatedModel> ofTheDead = Collections.synchronizedSet(Collections.newSetFromMap(new WeakHashMap<>()));
    private static Field modelTransforms;
    private static Field previewModel;
    private static boolean broken;

    private Heights() {
    }

    static float clamp(float height) {
        return Float.isNaN(height) ? 1f : Math.max(MIN, Math.min(MAX, height));
    }

    public static float set(String username, float height) {
        String name = username == null ? "" : username;
        float h = clamp(height);
        if (Math.abs(h - 1f) < 0.001f) {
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

    static float of(AnimationPlayer skeleton) {
        Float h = bySkeleton.isEmpty() ? null : bySkeleton.get(skeleton);
        return h == null ? 1f : h;
    }

    public static void note(AnimationPlayer skeleton, IsoGameCharacter chr) {
        if (skeleton == null || chr == null || (byPlayer.isEmpty() && bySkeleton.isEmpty())) return;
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
        float h = clamp(height);
        if (Math.abs(h - 1f) < 0.001f) bySkeleton.remove(skeleton);
        else bySkeleton.put(skeleton, h);
    }

    public static void previewUI(Object ui, float height) {
        AnimatedModel model = animatedModelOf(ui);
        if (model == null) return;
        float h = clamp(height);
        if (Math.abs(h - 1f) < 0.001f) byPreview.remove(model);
        else byPreview.put(model, h);
        preview(model.getAnimationPlayer(), h);
    }

    /** The game draws many dead with one and the same model, so a height must not stay behind for the next. */
    static void lay(AnimatedModel model, Float height) {
        if (height == null) {
            if (!ofTheDead.isEmpty() && ofTheDead.remove(model)) previewUI(model, 1f);
            return;
        }
        ofTheDead.add(model);
        previewUI(model, height);
    }

    public static void follow(AnimatedModel model, AnimationPlayer skeleton) {
        if (model == null || skeleton == null || byPreview.isEmpty()) return;
        Float h = byPreview.get(model);
        if (h != null && !h.equals(bySkeleton.get(skeleton))) bySkeleton.put(skeleton, h);
    }

    public static void forget(AnimationPlayer skeleton) {
        if (skeleton != null) bySkeleton.remove(skeleton);
    }

    private static AnimatedModel animatedModelOf(Object ui) {
        if (ui == null) return null;
        if (ui instanceof AnimatedModel model) return model;
        try {
            if (previewModel == null) {
                Field f = ui.getClass().getDeclaredField("animatedModel");
                f.setAccessible(true);
                previewModel = f;
            }
            return previewModel.get(ui) instanceof AnimatedModel model ? model : null;
        } catch (ReflectiveOperationException | RuntimeException e) {
            System.out.println("[RVFBodyModel] height preview needs a UI3DModel: " + e);
            return null;
        }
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
