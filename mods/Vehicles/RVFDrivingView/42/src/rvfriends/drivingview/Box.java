package rvfriends.drivingview;

import org.joml.Matrix4f;
import org.joml.Vector3f;

/** The box round everything one towed vehicle draws, lying along the vehicle, in the scene's own coordinates. */
final class Box {
    final int vehicle;
    private final Matrix4f sceneToBox, boxToScene;
    private final float lowX, lowY, lowZ, highX, highY, highZ;

    private Box(int vehicle, Matrix4f sceneToBox, Matrix4f boxToScene, Vector3f low, Vector3f high) {
        this.vehicle = vehicle;
        this.sceneToBox = sceneToBox;
        this.boxToScene = boxToScene;
        lowX = low.x;
        lowY = low.y;
        lowZ = low.z;
        highX = high.x;
        highY = high.y;
        highZ = high.z;
    }

    /** How much of the straight line between two scene points runs inside the box, in scene units. */
    float lengthInside(float fromX, float fromY, float fromZ, float toX, float toY, float toZ) {
        Matrix4f m = sceneToBox;
        float ax = m.m00() * fromX + m.m10() * fromY + m.m20() * fromZ + m.m30();
        float ay = m.m01() * fromX + m.m11() * fromY + m.m21() * fromZ + m.m31();
        float az = m.m02() * fromX + m.m12() * fromY + m.m22() * fromZ + m.m32();
        float bx = m.m00() * toX + m.m10() * toY + m.m20() * toZ + m.m30();
        float by = m.m01() * toX + m.m11() * toY + m.m21() * toZ + m.m31();
        float bz = m.m02() * toX + m.m12() * toY + m.m22() * toZ + m.m32();
        float[] inside = {0f, 1f};
        if (!clip(ax, bx - ax, lowX, highX, inside)) return 0f;
        if (!clip(ay, by - ay, lowY, highY, inside)) return 0f;
        if (!clip(az, bz - az, lowZ, highZ, inside)) return 0f;
        float x = toX - fromX, y = toY - fromY, z = toZ - fromZ;
        return (inside[1] - inside[0]) * (float) Math.sqrt(x * x + y * y + z * z);
    }

    /** How far a scene point is from the box, in scene units: 0 inside it. */
    float distance(float x, float y, float z) {
        Matrix4f m = sceneToBox;
        float bx = m.m00() * x + m.m10() * y + m.m20() * z + m.m30();
        float by = m.m01() * x + m.m11() * y + m.m21() * z + m.m31();
        float bz = m.m02() * x + m.m12() * y + m.m22() * z + m.m32();
        float dx = bx - Math.max(lowX, Math.min(highX, bx));
        float dy = by - Math.max(lowY, Math.min(highY, by));
        float dz = bz - Math.max(lowZ, Math.min(highZ, bz));
        Matrix4f b = boxToScene;
        float sx = b.m00() * dx + b.m10() * dy + b.m20() * dz;
        float sy = b.m01() * dx + b.m11() * dy + b.m21() * dz;
        float sz = b.m02() * dx + b.m12() * dy + b.m22() * dz;
        return (float) Math.sqrt(sx * sx + sy * sy + sz * sz);
    }

    private static boolean clip(float from, float step, float low, float high, float[] inside) {
        if (Math.abs(step) < 1e-6f) return from >= low && from <= high;
        float enters = (low - from) / step, leaves = (high - from) / step;
        inside[0] = Math.max(inside[0], Math.min(enters, leaves));
        inside[1] = Math.min(inside[1], Math.max(enters, leaves));
        return inside[0] < inside[1];
    }

    @Override
    public String toString() {
        return String.format(java.util.Locale.ROOT, "%.2f x %.2f x %.2f", highX - lowX, highY - lowY, highZ - lowZ);
    }

    /** Collects the models of one vehicle as Viewpoint places them; the first model sets which way the box lies. */
    static final class Builder {
        private final Matrix4f sceneToBox = new Matrix4f(), boxToScene = new Matrix4f(), modelToBox = new Matrix4f();
        private final Vector3f low = new Vector3f(), high = new Vector3f(), corner = new Vector3f();
        private boolean started, usable;
        private int vehicle;

        void clear(int vehicle) {
            this.vehicle = vehicle;
            started = usable = false;
        }

        void add(Matrix4f placed, Vector3f meshLow, Vector3f meshHigh) {
            if (meshLow.x > meshHigh.x) return;
            if (!started) {
                started = true;
                float size = placed.determinant3x3();
                usable = size != 0f && Float.isFinite(size);
                if (usable) {
                    placed.invertAffine(sceneToBox);
                    boxToScene.set(placed);
                }
                low.set(Float.POSITIVE_INFINITY);
                high.set(Float.NEGATIVE_INFINITY);
            }
            if (!usable) return;
            sceneToBox.mulAffine(placed, modelToBox);
            for (int i = 0; i < 8; i++) {
                corner.set((i & 1) == 0 ? meshLow.x : meshHigh.x, (i & 2) == 0 ? meshLow.y : meshHigh.y,
                    (i & 4) == 0 ? meshLow.z : meshHigh.z);
                modelToBox.transformPosition(corner);
                low.min(corner);
                high.max(corner);
            }
        }

        Box build() {
            boolean whole = started && usable && low.isFinite() && high.isFinite();
            return whole ? new Box(vehicle, new Matrix4f(sceneToBox), new Matrix4f(boxToScene), low, high) : null;
        }
    }
}
