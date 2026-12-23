package rvfriends.aim;

import org.joml.Matrix3f;
import org.joml.Matrix4f;
import org.joml.Quaternionf;
import org.joml.Vector3f;

import viewpoint.render.HeldArms;
import viewpoint.render.ModelDraws;
import viewpoint.render.WorldRenderer;

/** Brings the drawn gun, and the arms that hold it, from where Viewpoint holds it to where its sights are at the eye. */
final class HeldGun {
    static final float RIFLE_FROM_EYE = 0.09f, PISTOL_FROM_EYE = 0.27f, NEAREST_TO_EYE = 0.065f;
    private static final double FRONT_SEEN_FROM = 0.8, BARREL_LEADS_ASTRAY = Math.toRadians(3);
    static final float EYE_AHEAD_OF_BUTT = 0.17f, PISTOL_SIGHT_AHEAD_OF_BACK = 0.04f;
    static final float RED_DOT_FROM_EYE = 0.12f, RED_DOT_FARTHEST = 0.45f;
    private static final float LENS_HIDDEN = 0.001f;
    private static final float RIFLE_PIVOT_BEHIND = 0.03f, RIFLE_PIVOT_BELOW = 0.03f;
    private static final float PISTOL_PIVOT_BEHIND = 0.03f, PISTOL_PIVOT_BELOW = 0.075f;

    private static final Vector3f right = new Vector3f(), up = new Vector3f(), ahead = new Vector3f(), eye = new Vector3f();
    private static final Vector3f aim = new Vector3f(), aimUp = new Vector3f(), aimRight = new Vector3f();
    private static final Vector3f rear = new Vector3f(), way = new Vector3f(), top = new Vector3f(), side = new Vector3f();
    private static final Vector3f place = new Vector3f(), flippedUp = new Vector3f(), astray = new Vector3f();
    private static final Vector3f rearSeen = new Vector3f(), frontSeen = new Vector3f(), size = new Vector3f();
    private static final Matrix3f held = new Matrix3f(), wanted = new Matrix3f();
    private static final Quaternionf turn = new Quaternionf(), unturned = new Quaternionf();
    private static final Matrix4f model = new Matrix4f(), move = new Matrix4f(), local = new Matrix4f();
    private static final int[] moved = new int[64];
    private static int movedCount;

    /** Where a shot goes, as tangents right and up of the look: over the drawn front sight, or through the red dot, once the gun is up. Before, it goes
     *  where a shot from the hip would and leans a little toward the barrel, which points at the ground when the raise begins. */
    static double pointsRight, pointsUp;
    static final Vector3f overFront = new Vector3f();

    static Vector3f barrel() {
        return way;
    }

    /** @return false, with nothing changed, when the gun can't be placed */
    static boolean draw(ModelDraws source, ModelDraws drawn, GunModel.Line line, Carry carry, Recoil recoil, boolean rifle) {
        float[] values = (float[]) GunModel.VALUES.get(drawn);
        Matrix4f view = WorldRenderer.handView;
        right.set(view.m00(), view.m10(), view.m20());
        up.set(view.m01(), view.m11(), view.m21());
        ahead.set(-view.m02(), -view.m12(), -view.m22());
        view.originAffine(eye);

        model.set(values, GunModel.root() * GunModel.FLOATS_A_DRAW);
        model.transformPosition(rear.set(line.rear));
        model.transformPosition(overFront.set(line.front));
        way.set(overFront).sub(rear).normalize();
        model.transformDirection(top.set(line.up));
        top.fma(-top.dot(way), way).normalize();
        way.cross(top, side);
        held.set(way, top, side);

        aim.set(ahead).fma((float) (carry.wanderRight() + Math.tan(carry.trailAcross())), right)
            .fma((float) (carry.wanderUp() + Math.tan(carry.trailUp())), up).normalize();
        aimUp.set(up).fma(-up.dot(aim), aim).normalize();
        aim.cross(aimUp, aimRight);
        float behind = rifle ? RIFLE_PIVOT_BEHIND : PISTOL_PIVOT_BEHIND, below = rifle ? RIFLE_PIVOT_BELOW : PISTOL_PIVOT_BELOW;
        float fromEye = fromEye(line, rifle, model.getScale(size).y);
        place.set(eye).fma(fromEye - behind, aim).fma((float) carry.shakeAcross(), aimRight)
            .fma((float) carry.shakeUp() - below, aimUp);
        float cos = (float) Math.cos(recoil.flip()), sin = (float) Math.sin(recoil.flip());
        flippedUp.set(aimUp).mul(cos).fma(-sin, aim);
        aim.mul(cos).fma(sin, aimUp);
        aimUp.set(flippedUp);
        place.fma(behind - (float) recoil.push(), aim).fma(below, aimUp);
        float reach = place.sub(eye, side).dot(ahead);
        if (reach < NEAREST_TO_EYE) place.fma(NEAREST_TO_EYE - reach, ahead);

        aim.cross(aimUp, side);
        wanted.set(aim, aimUp, side).mul(held.transpose());
        turn.setFromNormalized(wanted).normalize();
        float share = (float) carry.eased();
        if (share < 1) unturned.identity().slerp(turn, share, turn);
        rear.lerp(place, share, place);
        move.translationRotate(place.x, place.y, place.z, turn).translate(-rear.x, -rear.y, -rear.z);
        if (!move.isFinite()) return false;

        turn.transform(way);
        double atEye = Carry.eased(Math.max(0, (carry.raised() - FRONT_SEEN_FROM) / (1 - FRONT_SEEN_FROM)));
        move.transformPosition(overFront).sub(eye);
        if (line.redDot()) {
            move.transformPosition(rear, rearSeen).sub(eye);
            Dot.show(way, rearSeen, frontSeen.set(overFront), line.opening * size.y);
            overFront.set(way);
        } else {
            overFront.normalize();
        }
        double wanderRight = carry.wanderRight(), wanderUp = carry.wanderUp();
        float depth = way.dot(ahead);
        astray.set(way).fma((float) -wanderRight * depth, right).fma((float) -wanderUp * depth, up);
        double lean = lean(astray) * share;
        pointsRight = mix(wanderRight + astray.dot(right) * lean, tangent(overFront, right), atEye);
        pointsUp = mix(wanderUp + astray.dot(up) * lean, tangent(overFront, up), atEye);
        float larger = 1 + (Settings.LARGER.get() - 1) * share;
        if (larger > 1) move.scaleAroundLocal(larger, eye.x, eye.y, eye.z);
        apply(source, drawn, values, line.redDot() && carry.raised() >= FRONT_SEEN_FROM);
        return true;
    }

    /** A red dot sits farther ahead than the gun's rear sight, but the head stays where it is behind the gun. */
    static float fromEye(GunModel.Line line, boolean rifle, float scale) {
        float iron = rifle ? RIFLE_FROM_EYE : Settings.PISTOL_FROM_EYE.get();
        if (!line.redDot()) return iron;
        float asHeld = line.aheadOfButt * scale + (rifle ? -EYE_AHEAD_OF_BUTT : iron - PISTOL_SIGHT_AHEAD_OF_BACK);
        return Math.max(RED_DOT_FROM_EYE, Math.min(RED_DOT_FARTHEST, asHeld));
    }

    private static double tangent(Vector3f direction, Vector3f along) {
        float depth = direction.dot(ahead);
        return depth > 0.2f ? direction.dot(along) / depth : 0;
    }

    /** What turns how far the barrel points past the hip's line into a tangent of at most a few degrees. */
    private static double lean(Vector3f barrel) {
        double across = Math.hypot(barrel.dot(right), barrel.dot(up));
        return across < 1e-6 ? 1 : Math.tan(Math.min(BARREL_LEADS_ASTRAY, Math.atan2(across, barrel.dot(ahead)))) / across;
    }

    private static double mix(double from, double to, double share) {
        return from + (to - from) * share;
    }

    private static void apply(ModelDraws source, ModelDraws drawn, float[] values, boolean lookingThrough) {
        HeldArms arms = source.arms;
        int[] palette = (int[]) GunModel.PALETTE.get(source), shadow = (int[]) GunModel.SHADOW_PALETTE.get(source);
        int bones = (int) GunModel.BONES.get(source), end = Math.min(source.count(), arms.first + arms.count);
        movedCount = 0;
        for (int draw = arms.first; draw < end; draw++) {
            if (palette[draw] < 0) continue;
            model.set(values, draw * GunModel.FLOATS_A_DRAW);
            float size = model.determinant3x3();
            if (!(Math.abs(size) > 1e-9f)) continue;
            local.set(model).invertAffine().mul(move).mul(model);
            bones(drawn, palette[draw], bones, arms.bones);
            bones(drawn, shadow[draw], bones, arms.bones);
        }
        for (int i = 0; i < arms.heldCount; i++) {
            int at = arms.held[i] * GunModel.FLOATS_A_DRAW;
            move.mul(model.set(values, at), model);
            if (lookingThrough && GunModel.lens(source, arms.held[i])) model.scale(LENS_HIDDEN);
            model.get(values, at);
        }
    }

    private static void bones(ModelDraws drawn, int first, int limit, int[] arms) {
        if (first < 0) return;
        for (int i = 0; i < movedCount; i++) if (moved[i] == first) return;
        if (movedCount == moved.length) return;
        moved[movedCount++] = first;
        for (int bone : arms) if (first + bone < limit) drawn.move(first + bone, local);
    }

    private HeldGun() {}
}
