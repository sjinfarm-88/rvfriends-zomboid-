package rvfriends.drivingview;

import viewpoint.platform.GlProgram;
import viewpoint.render.CameraClear;

/** Widens the hole Viewpoint cuts between the third-person camera and the player while what they tow is in the way.
 *  A look back, which has no hole, leaves it as it is for when the view returns. Runs on the render thread. */
final class SeeThrough {
    static final float OPENS_IN_SECONDS = 0.1f;
    static final float LENGTH_THAT_HIDES = 0.6f;
    static final float SHARE_HIDDEN_THAT_OPENS = 0.3f;
    static final float LOOKED_AT_ACROSS = 1.0f, LOOKED_AT_UP = 0.7f;
    private static final float VIEWPOINTS_EDGE = 0.3f;

    private static float open, chestX, chestY, chestZ;
    private static boolean timed, held;
    private static long frameNanos;

    static void frame(boolean on, boolean models, float[] eye, float x, float y, float z, long now) {
        held = Carry.lookBackPlacedSinceLastAsked();
        if (held) {
            frameNanos = now;
            return;
        }
        chestX = x;
        chestY = y;
        chestZ = z;
        Box[] towed = Settings.SEE_THROUGH.get() ? Towed.drawn() : Towed.NOTHING;
        LeftOut.decide(towed, eye[0], eye[1], eye[2]);
        float wanted = !on || !models || towed.length == 0 ? 0f
            : smooth(shareHidden(towed, eye[0], eye[1], eye[2], x, y, z) / SHARE_HIDDEN_THAT_OPENS);
        float seconds = timed ? Math.min(0.25f, (now - frameNanos) * 1e-9f) : Float.POSITIVE_INFINITY;
        frameNanos = now;
        timed = true;
        float before = open;
        open += (wanted - open) * (float) -Math.expm1(-seconds / OPENS_IN_SECONDS);
        if (Math.abs(wanted - open) < 0.001f) open = wanted;
        Trace.seeThrough(before, open);
    }

    static void apply(GlProgram program) {
        if (held || open == 0f || !program.has("uClearEye")) return;
        float width = width();
        float edge = Math.max(VIEWPOINTS_EDGE, Settings.SEE_THROUGH_SOFT_EDGE.get() * width);
        program.set("uClearChest", chestX, chestY, chestZ, width);
        program.set("uClearShape", CameraClear.CAMERA_RADIUS, CameraClear.SPHERE_IN, CameraClear.SPHERE_OUT,
            VIEWPOINTS_EDGE + (edge - VIEWPOINTS_EDGE) * open);
    }

    static float width() {
        float widest = Math.max(CameraClear.CHEST_RADIUS, Settings.SEE_THROUGH_WIDTH.get());
        return CameraClear.CHEST_RADIUS + (widest - CameraClear.CHEST_RADIUS) * open;
    }

    /** Of five lines of sight to the player's vehicle (its middle and four points round it), the share a drawn tow blocks. */
    static float shareHidden(Box[] towed, float eyeX, float eyeY, float eyeZ, float x, float y, float z) {
        float alongX = x - eyeX, alongZ = z - eyeZ;
        float flat = (float) Math.sqrt(alongX * alongX + alongZ * alongZ);
        float acrossX = flat < 1e-4f ? LOOKED_AT_ACROSS : -alongZ / flat * LOOKED_AT_ACROSS;
        float acrossZ = flat < 1e-4f ? 0f : alongX / flat * LOOKED_AT_ACROSS;
        return (hidden(towed, eyeX, eyeY, eyeZ, x, y, z)
            + hidden(towed, eyeX, eyeY, eyeZ, x + acrossX, y, z + acrossZ)
            + hidden(towed, eyeX, eyeY, eyeZ, x - acrossX, y, z - acrossZ)
            + hidden(towed, eyeX, eyeY, eyeZ, x, y + LOOKED_AT_UP, z)
            + hidden(towed, eyeX, eyeY, eyeZ, x, y - LOOKED_AT_UP, z)) / 5f;
    }

    private static float hidden(Box[] towed, float eyeX, float eyeY, float eyeZ, float x, float y, float z) {
        float longest = 0f;
        for (Box box : towed) {
            if (!LeftOut.isLeftOut(box)) longest = Math.max(longest, box.lengthInside(eyeX, eyeY, eyeZ, x, y, z));
        }
        return Math.min(1f, longest / LENGTH_THAT_HIDES);
    }

    private static float smooth(float share) {
        float t = Math.max(0f, Math.min(1f, share));
        return t * t * (3f - 2f * t);
    }

    private SeeThrough() {}
}
