package rvfbodymodel;

import org.lwjgl.util.vector.Matrix4f;
import zombie.core.skinnedmodel.animation.AnimationPlayer;
import zombie.core.skinnedmodel.model.SkinningData;

/** The game's animations tip the head forward, so our faces would look at the ground. This lifts the head to eye level, and hats, hair and glasses go along. */
public final class HeadLift {
    private static final double WOMAN = Math.toRadians(7.5);
    private static final double MAN = Math.toRadians(12);
    private static final double WHOLE_FROM = Math.toRadians(6);
    private static final double BENT = 0.55;
    private static final double UPRIGHT = 0.85;

    private HeadLift() {
    }

    public static void apply(AnimationPlayer player) {
        String body = player == null ? null : Bodies.bodyOf(player.getModel());
        SkinningData bones = body == null ? null : player.getSkinningData();
        Integer head = bones == null ? null : bones.boneIndices.get(Garments.HEAD);
        if (head == null || head >= player.getModelTransformsCount()) return;
        Matrix4f joint = player.getModelTransformAt(head);
        double angle = angle(joint, body.startsWith("F_"));
        if (angle == 0) return;
        Matrix4f back = Matrix4f.invert(joint, null);
        if (back == null) return;
        turn(joint, angle);
        Matrix4f change = Matrix4f.mul(back, joint, null);
        for (int bone = 0; bone < player.getModelTransformsCount(); bone++) {
            if (bone != head && under(bones, bone, head)) Matrix4f.mul(player.getModelTransformAt(bone), change, player.getModelTransformAt(bone));
        }
    }

    /** The face looks along the bone's third axis and the first one runs up through the crown. A head that lies or looks up stays as it is. */
    static double angle(Matrix4f joint, boolean female) {
        double ahead = Math.sqrt(joint.m02 * joint.m02 + joint.m12 * joint.m12 + joint.m22 * joint.m22);
        double up = Math.sqrt(joint.m00 * joint.m00 + joint.m10 * joint.m10 + joint.m20 * joint.m20);
        if (ahead < 1e-6 || up < 1e-6) return 0;
        double tipped = Math.asin(Math.clamp(-joint.m12 / ahead, -1, 1));
        return (female ? WOMAN : MAN) * smooth(tipped / WHOLE_FROM) * smooth((joint.m10 / up - BENT) / (UPRIGHT - BENT));
    }

    private static void turn(Matrix4f joint, double angle) {
        float c = (float) Math.cos(angle), s = (float) Math.sin(angle);
        float x = joint.m00, y = joint.m10, z = joint.m20;
        joint.m00 = c * x - s * joint.m02;
        joint.m10 = c * y - s * joint.m12;
        joint.m20 = c * z - s * joint.m22;
        joint.m02 = c * joint.m02 + s * x;
        joint.m12 = c * joint.m12 + s * y;
        joint.m22 = c * joint.m22 + s * z;
    }

    private static boolean under(SkinningData bones, int bone, int top) {
        for (int b = bone, steps = 0; b >= 0 && steps < bones.numBones(); b = bones.getParentBoneIdx(b), steps++) if (b == top) return true;
        return false;
    }

    private static double smooth(double t) {
        double x = Math.clamp(t, 0, 1);
        return x * x * (3 - 2 * x);
    }
}
