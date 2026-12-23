package rvfriends.roadphysics;

import org.joml.Vector3f;
import zombie.vehicles.BaseVehicle;

/** The rope as it is seen: whole metres with one shorter piece, hanging down when nothing pulls on it. */
final class Rope {
    private static final float TIGHT = 0.004f;
    private static final float TIGHTENS = 6f;
    private static final float OVER_THE_GROUND = 0.02f;

    private final Vector3f last = new Vector3f();
    private final Vector3f next = new Vector3f();
    private final Vector3f beyond = new Vector3f();
    private final Strand atTruck;
    private Strand atLoad;
    private BaseVehicle load;
    private float hangs = 0.1f;

    Rope(BaseVehicle truck) {
        atTruck = new Strand(truck);
    }

    /** The half next to the load is a part of the load, so that it shows when only that is in view. */
    void lay(Vector3f from, Vector3f to, BaseVehicle onto, float slack, float floor, float dt) {
        if (onto != load) {
            if (atLoad != null) atLoad.remove();
            load = onto;
            atLoad = onto == null ? null : new Strand(onto);
        }
        hangs += (Math.max(TIGHT, slack) - hangs) * Math.min(1f, dt * TIGHTENS);
        atTruck.begin();
        if (atLoad != null) atLoad.begin();
        float length = from.distance(to);
        int pieces = Math.max(1, (int) Math.ceil(length));
        last.set(from);
        for (int i = 1; i <= pieces; i++) {
            float t = Math.min(1f, i / length);
            from.lerp(to, t, next);
            next.y = Math.max(Math.min(next.y, floor + OVER_THE_GROUND), next.y - 4f * hangs * length * t * (1f - t));
            Strand side = atLoad != null && t > 0.5f ? atLoad : atTruck;
            side.lay(Strand.ROPE, last, next, true);
            if (i == pieces) side.lay(Strand.HOOK, next, next.add(next.sub(last, beyond), beyond), false);
            last.set(next);
        }
        atTruck.end();
        if (atLoad != null) atLoad.end();
    }

    void remove() {
        atTruck.remove();
        if (atLoad != null) atLoad.remove();
    }
}
