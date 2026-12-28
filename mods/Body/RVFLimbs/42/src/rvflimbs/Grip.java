package rvflimbs;

import java.util.Collections;
import java.util.HashMap;
import java.util.Map;
import java.util.WeakHashMap;
import org.joml.Matrix4f;
import org.joml.Quaternionf;
import org.joml.Vector3f;
import zombie.characters.IsoPlayer;
import zombie.core.math.PZMath;
import zombie.core.skinnedmodel.animation.AnimationPlayer;
import zombie.core.skinnedmodel.model.ModelInstance;
import zombie.inventory.types.HandWeapon;

/** The game uses a weapon with the right hand only. With the right arm lost, the left hand holds it as the right one would, grips an aimed gun on its line of fire and moves as the right arm's mirror image for the rest. */
public final class Grip {
    private static final String LEFT = "Bip01_L_", RIGHT = "Bip01_R_", GUN_RIGHT = "Bip01_Prop1", GUN_LEFT = "Bip01_Prop2";
    private static final String[] ARM = { "Clavicle", "UpperArm", "Forearm", "Hand", "Finger0", "Finger1" }, FINGERS = { "Finger0", "Finger1" };
    private static final String[] RELOADING = { "isLoading", "isUnloading", "isRacking" };
    private static final float SECONDS_TO_GRIP = 0.15f, STRAIGHTEST = 0.999f, MOST_BENT = 1.01f, TINY = 1.0E-5f;
    private static final Map<AnimationPlayer, Hold> holds = Collections.synchronizedMap(new WeakHashMap<>());

    private static final Map<AnimationPlayer, Map<Integer, Matrix4f>> gamesOwn = Collections.synchronizedMap(new WeakHashMap<>());

    private enum Use { NONE, CARRIED, AIMED, MIRRORED }

    private record Hold(float held, float aimed, float mirrored) {
        Hold towards(Use use, float step) {
            return new Hold(moved(held, use != Use.NONE, step), moved(aimed, use == Use.AIMED, step), moved(mirrored, use == Use.MIRRORED, step));
        }

        private static float moved(float now, boolean up, float step) {
            return PZMath.clamp(now + (up ? step : -step), 0f, 1f);
        }
    }

    private static final Hold LET_GO = new Hold(0f, 0f, 0f);

    private Grip() {
    }

    public static void pose(AnimationPlayer skeleton) {
        if (skeleton.parentPlayer != null || !(skeleton.getIsoGameCharacter() instanceof IsoPlayer player)) return;
        ModelInstance held = Held.weaponInLeft(player);
        if (held == null && holds.isEmpty()) return;
        Use use = held == null ? Use.NONE : useOf(player);
        Hold hold = holds.getOrDefault(skeleton, LET_GO).towards(use, skeleton.getBoneTransformsTimeDelta() / SECONDS_TO_GRIP);
        if (hold.equals(LET_GO)) holds.remove(skeleton);
        else holds.put(skeleton, hold);
        LeftArm arm = new LeftArm(skeleton, held);
        if (!arm.isWhole()) return;
        gamesOwn.put(skeleton, arm.locals());
        arm.takeOver(Held.placeInHand(held, true));
        if (hold.equals(LET_GO)) return;
        arm.closeHand(hold.held);
        if (hold.mirrored > 0) arm.mirrorRightArm(hold.mirrored);
        if (hold.aimed > 0) arm.reachForGun(hold.aimed);
    }

    // Forced by the game: it mixes the bones of the last frame into the next one, so a pose left in them would add up.
    public static void giveBack(AnimationPlayer skeleton) {
        Map<Integer, Matrix4f> own = gamesOwn.isEmpty() ? null : gamesOwn.remove(skeleton);
        if (own != null && !skeleton.isBoneTransformsNeedFirstFrame()) own.forEach((bone, local) -> put(skeleton, bone, local));
    }

    private static void put(AnimationPlayer skeleton, int bone, Matrix4f local) {
        skeleton.boneTransforms[bone].set(PZMath.convertMatrix(local.transpose(), new org.lwjgl.util.vector.Matrix4f()));
    }

    private static Use useOf(IsoPlayer player) {
        if (!(player.getPrimaryHandItem() instanceof HandWeapon weapon)) return Use.NONE;
        for (String variable : RELOADING) if (player.getVariableBoolean(variable)) return Use.MIRRORED;
        if (player.isPerformingShoveAnimation()) return Use.MIRRORED;
        if (!player.isAiming() && !player.isPerformingAttackAnimation()) return weapon.isTwoHandWeapon() ? Use.NONE : Use.CARRIED;
        return weapon.isAimedFirearm() ? Use.AIMED : Use.MIRRORED;
    }

    private static final class LeftArm {
        private final AnimationPlayer skeleton;
        private final int upperArm, forearm, hand, weapon;
        private final Matrix4f inRightHand;

        LeftArm(AnimationPlayer skeleton, ModelInstance held) {
            this.skeleton = skeleton;
            inRightHand = Held.placeInHand(held, false);
            upperArm = bone(LEFT + "UpperArm");
            forearm = bone(LEFT + "Forearm");
            hand = bone(LEFT + "Hand");
            weapon = bone(GUN_LEFT);
        }

        boolean isWhole() {
            for (String part : ARM) if (bone(LEFT + part) < 0 || bone(RIGHT + part) < 0) return false;
            return weapon >= 0 && bone(GUN_RIGHT) >= 0;
        }

        Map<Integer, Matrix4f> locals() {
            Map<Integer, Matrix4f> out = new HashMap<>();
            for (String part : ARM) out.put(bone(LEFT + part), local(bone(LEFT + part)));
            out.put(weapon, local(weapon));
            return out;
        }

        void takeOver(Matrix4f inLeftHand) {
            put(weapon, local(weapon).mul(inLeftHand).mul(new Matrix4f(inRightHand).invert()));
        }

        private Matrix4f drawn(int bone) {
            return model(bone).mul(inRightHand);
        }

        private void hold(Matrix4f held) {
            put(weapon, model(parent(weapon)).invert().mul(model(hand)).mul(held).mul(new Matrix4f(inRightHand).invert()));
        }

        void mirrorRightArm(float grip) {
            holdMirrored(ARM, grip);
        }

        void closeHand(float grip) {
            holdMirrored(FINGERS, grip);
        }

        private void holdMirrored(String[] parts, float grip) {
            Matrix4f heldNow = model(hand).invert().mul(drawn(weapon));
            for (String part : parts) turn(bone(LEFT + part), mirroredLocal(part), grip);
            Matrix4f held = new Matrix4f().scaling(1, -1, 1).mul(model(bone(RIGHT + "Hand")).invert()).mul(drawn(bone(GUN_RIGHT))).scale(-1, 1, 1);
            hold(between(heldNow, held, grip));
        }

        void reachForGun(float grip) {
            Matrix4f gun = drawn(bone(GUN_RIGHT));
            Matrix4f mirror = new Matrix4f(gun).scale(-1, 1, 1).mul(new Matrix4f(gun).invert());
            Matrix4f mirroredUpper = mirrored(mirror, "UpperArm"), mirroredFore = mirrored(mirror, "Forearm"), mirroredHand = mirrored(mirror, "Hand");
            Matrix4f heldNow = model(hand).invert().mul(drawn(weapon));

            Vector3f shoulder = model(upperArm).getTranslation(new Vector3f());
            Vector3f toElbow = local(forearm).getTranslation(new Vector3f()), toHand = local(hand).getTranslation(new Vector3f());
            Vector3f wanted = mirroredHand.getTranslation(new Vector3f());
            Vector3f wrist = reach(shoulder, wanted, toElbow.length(), toHand.length());
            Vector3f elbow = elbow(shoulder, wrist, model(forearm).getTranslation(new Vector3f()), toElbow.length(), toHand.length());
            Matrix4f newUpper = pointed(mirroredUpper, toElbow, shoulder, elbow);
            Matrix4f newFore = pointed(mirroredFore, toHand, elbow, wrist);
            Matrix4f newHand = new Matrix4f(mirroredHand).setTranslation(wrist);
            Matrix4f newGun = new Matrix4f().translation(new Vector3f(wrist).sub(wanted)).mul(gun);

            turn(upperArm, model(parent(upperArm)).invert().mul(newUpper), grip);
            turn(forearm, new Matrix4f(newUpper).invert().mul(newFore), grip);
            turn(hand, new Matrix4f(newFore).invert().mul(newHand), grip);
            for (String finger : FINGERS) turn(bone(LEFT + finger), mirroredLocal(finger), grip);
            hold(between(heldNow, newHand.invert().mul(newGun), grip));
        }

        // Forced by the game: the bones of the left arm are those of the right one in a mirror, each with its y axis turned round.
        private Matrix4f mirrored(Matrix4f mirror, String part) {
            return new Matrix4f(mirror).mul(model(bone(RIGHT + part))).scale(1, -1, 1);
        }

        private Matrix4f mirroredLocal(String part) {
            return new Matrix4f().scaling(1, -1, 1).mul(local(bone(RIGHT + part))).scale(1, -1, 1);
        }

        private static Vector3f reach(Vector3f shoulder, Vector3f wanted, float upper, float fore) {
            Vector3f way = new Vector3f(wanted).sub(shoulder);
            float far = way.length();
            if (far < TINY) return new Vector3f(shoulder).add(upper + fore, 0, 0);
            float length = PZMath.clamp(far, Math.abs(upper - fore) * MOST_BENT + TINY, (upper + fore) * STRAIGHTEST);
            return way.mul(length / far).add(shoulder);
        }

        private static Vector3f elbow(Vector3f shoulder, Vector3f wrist, Vector3f elbowNow, float upper, float fore) {
            Vector3f way = new Vector3f(wrist).sub(shoulder);
            float far = way.length();
            way.div(far);
            Vector3f out = across(way, new Vector3f(elbowNow).sub(shoulder));
            if (out.length() < TINY) out = way.orthogonalizeUnit(way, new Vector3f());
            float along = (upper * upper - fore * fore + far * far) / (2 * far);
            float aside = (float) Math.sqrt(Math.max(0f, upper * upper - along * along));
            return new Vector3f(shoulder).add(way.mul(along)).add(out.normalize(aside));
        }

        private static Vector3f across(Vector3f way, Vector3f v) {
            return v.sub(new Vector3f(way).mul(v.dot(way)));
        }

        private static Matrix4f pointed(Matrix4f bone, Vector3f toChild, Vector3f from, Vector3f to) {
            Vector3f points = bone.transformDirection(new Vector3f(toChild)), should = new Vector3f(to).sub(from);
            Quaternionf turn = new Quaternionf().rotationTo(points, should);
            return new Matrix4f().rotation(turn).mul(bone).setTranslation(from);
        }

        private void turn(int bone, Matrix4f wanted, float grip) {
            Matrix4f now = local(bone);
            put(bone, between(now, wanted.setTranslation(now.getTranslation(new Vector3f())), grip));
        }

        private static Matrix4f between(Matrix4f now, Matrix4f wanted, float grip) {
            if (grip >= 1f) return wanted;
            Quaternionf turn = now.getNormalizedRotation(new Quaternionf()).slerp(wanted.getNormalizedRotation(new Quaternionf()), grip);
            return new Matrix4f().rotation(turn).setTranslation(now.getTranslation(new Vector3f()).lerp(wanted.getTranslation(new Vector3f()), grip));
        }

        private int bone(String name) {
            return skeleton.getSkinningBoneIndex(name, -1);
        }

        private int parent(int bone) {
            return skeleton.getSkinningData().getBoneAt(bone).parent.index;
        }

        private Matrix4f model(int bone) {
            return fromGame(skeleton.getBoneModelTransform(bone, new org.lwjgl.util.vector.Matrix4f()));
        }

        private Matrix4f local(int bone) {
            return fromGame(skeleton.getBoneTransform(bone, new org.lwjgl.util.vector.Matrix4f()));
        }

        private void put(int bone, Matrix4f local) {
            Grip.put(skeleton, bone, local);
        }

        private static Matrix4f fromGame(org.lwjgl.util.vector.Matrix4f rows) {
            return PZMath.convertMatrix(rows, new Matrix4f()).transpose();
        }
    }
}
