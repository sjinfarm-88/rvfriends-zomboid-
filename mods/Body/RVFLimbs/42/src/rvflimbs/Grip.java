package rvflimbs;

import java.util.Collections;
import java.util.Map;
import java.util.WeakHashMap;
import org.joml.Matrix4f;
import org.joml.Quaternionf;
import org.joml.Vector3f;
import zombie.characters.IsoPlayer;
import zombie.core.math.PZMath;
import zombie.core.skinnedmodel.animation.AnimationPlayer;
import zombie.inventory.types.HandWeapon;

/** The game aims, swings and reloads with the right hand only. With the right arm lost, the weapon keeps that place and the left hand grips it as the right one would. */
public final class Grip {
    private static final String LEFT = "Bip01_L_", RIGHT = "Bip01_R_";
    private static final String[] RELOADING = { "isLoading", "isUnloading", "isRacking" };
    private static final float SECONDS_TO_GRIP = 0.15f, STRAIGHTEST = 0.999f, MOST_BENT = 1.01f, TINY = 1.0E-5f;
    private static final Map<AnimationPlayer, Float> gripping = Collections.synchronizedMap(new WeakHashMap<>());

    private Grip() {
    }

    public static void pose(AnimationPlayer skeleton) {
        if (skeleton.parentPlayer != null || !(skeleton.getIsoGameCharacter() instanceof IsoPlayer player)) return;
        boolean inUse = usesWeapon(player) && "Bip01_Prop2".equals(Held.bone(player.getModelInstance(), "Bip01_Prop1"));
        if (!inUse && gripping.isEmpty()) return;
        float step = skeleton.getBoneTransformsTimeDelta() / SECONDS_TO_GRIP;
        float grip = PZMath.clamp(gripping.getOrDefault(skeleton, 0f) + (inUse ? step : -step), 0f, 1f);
        if (grip == 0f) {
            gripping.remove(skeleton);
            return;
        }
        gripping.put(skeleton, grip);
        new LeftArm(skeleton).takeWeapon(grip);
    }

    private static boolean usesWeapon(IsoPlayer player) {
        if (!(player.getPrimaryHandItem() instanceof HandWeapon)) return false;
        if (player.isAiming() || player.isPerformingAttackAnimation()) return true;
        for (String variable : RELOADING) if (player.getVariableBoolean(variable)) return true;
        return false;
    }

    private static final class LeftArm {
        private final AnimationPlayer skeleton;
        private final int upperArm, forearm, hand, weapon;

        LeftArm(AnimationPlayer skeleton) {
            this.skeleton = skeleton;
            upperArm = bone(LEFT + "UpperArm");
            forearm = bone(LEFT + "Forearm");
            hand = bone(LEFT + "Hand");
            weapon = bone("Bip01_Prop2");
        }

        void takeWeapon(float grip) {
            int aimed = bone("Bip01_Prop1");
            if (upperArm < 0 || forearm < 0 || hand < 0 || weapon < 0 || aimed < 0 || bone(RIGHT + "Hand") < 0) return;
            Matrix4f gun = model(aimed);
            Matrix4f mirror = new Matrix4f(gun).scale(-1, 1, 1).mul(new Matrix4f(gun).invert());
            Matrix4f mirroredUpper = mirrored(mirror, "UpperArm"), mirroredFore = mirrored(mirror, "Forearm"), mirroredHand = mirrored(mirror, "Hand");
            Matrix4f heldNow = model(hand).invert().mul(model(weapon));

            Vector3f shoulder = model(upperArm).getTranslation(new Vector3f());
            Vector3f toElbow = local(forearm).getTranslation(new Vector3f()), toHand = local(hand).getTranslation(new Vector3f());
            Vector3f wanted = mirroredHand.getTranslation(new Vector3f());
            Vector3f wrist = reach(shoulder, wanted, toElbow.length(), toHand.length());
            Vector3f elbow = elbow(shoulder, wrist, mirroredFore.getTranslation(new Vector3f()), toElbow.length(), toHand.length());
            Matrix4f newUpper = pointed(mirroredUpper, toElbow, shoulder, elbow);
            Matrix4f newFore = pointed(mirroredFore, toHand, elbow, wrist);
            Matrix4f newHand = new Matrix4f(mirroredHand).setTranslation(wrist);
            Matrix4f newGun = new Matrix4f().translation(new Vector3f(wrist).sub(wanted)).mul(gun);

            turn(upperArm, model(parent(upperArm)).invert().mul(newUpper), grip);
            turn(forearm, new Matrix4f(newUpper).invert().mul(newFore), grip);
            turn(hand, new Matrix4f(newFore).invert().mul(newHand), grip);
            for (String finger : new String[] { "Finger0", "Finger1" }) {
                int left = bone(LEFT + finger), right = bone(RIGHT + finger);
                if (left >= 0 && right >= 0) turn(left, new Matrix4f().scaling(1, -1, 1).mul(local(right)).scale(1, -1, 1), grip);
            }
            Matrix4f held = between(heldNow, newHand.invert().mul(newGun), grip);
            put(weapon, model(parent(weapon)).invert().mul(model(hand)).mul(held));
        }

        // Forced by the game: the bones of the left arm are those of the right one in a mirror, each with its y axis turned round.
        private Matrix4f mirrored(Matrix4f mirror, String part) {
            return new Matrix4f(mirror).mul(model(bone(RIGHT + part))).scale(1, -1, 1);
        }

        private static Vector3f reach(Vector3f shoulder, Vector3f wanted, float upper, float fore) {
            Vector3f way = new Vector3f(wanted).sub(shoulder);
            float far = way.length();
            if (far < TINY) return new Vector3f(shoulder).add(upper + fore, 0, 0);
            float length = PZMath.clamp(far, Math.abs(upper - fore) * MOST_BENT + TINY, (upper + fore) * STRAIGHTEST);
            return way.mul(length / far).add(shoulder);
        }

        private Vector3f elbow(Vector3f shoulder, Vector3f wrist, Vector3f mirroredElbow, float upper, float fore) {
            Vector3f way = new Vector3f(wrist).sub(shoulder);
            float far = way.length();
            way.div(far);
            Vector3f out = across(way, new Vector3f(mirroredElbow).sub(shoulder));
            if (out.length() < TINY) out = across(way, model(forearm).getTranslation(new Vector3f()).sub(shoulder));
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
            skeleton.boneTransforms[bone].set(PZMath.convertMatrix(local.transpose(), new org.lwjgl.util.vector.Matrix4f()));
        }

        private static Matrix4f fromGame(org.lwjgl.util.vector.Matrix4f rows) {
            return PZMath.convertMatrix(rows, new Matrix4f()).transpose();
        }
    }
}
