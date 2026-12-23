package rvfriends.roadphysics;

import org.joml.Vector3f;
import se.krka.kahlua.vm.KahluaTable;
import zombie.Lua.LuaManager;
import zombie.vehicles.BaseVehicle;

/** Where people stand to put a rolled car back on its wheels: at its roof, or on either side when it lies on that. */
final class Lying {
    private static final float ON_ITS_ROOF = -0.7f;
    private static final float ROOM_FOR_A_PERSON = 0.6f;
    private static final float SINKS_IN = 0.1f;

    private final Vector3f forward = new Vector3f();
    private final Vector3f up = new Vector3f();
    private final Vector3f left = new Vector3f();
    private final Vector3f size;
    private final Vector3f middle;
    private final BaseVehicle vehicle;
    private final KahluaTable spots = LuaManager.platform.newTable();

    private Lying(BaseVehicle vehicle) {
        this.vehicle = vehicle;
        vehicle.getForwardVector(forward);
        vehicle.getUpVector(up);
        up.cross(forward, left);
        size = vehicle.getScript().getExtents();
        Vector3f offset = vehicle.getScript().getCenterOfMassOffset();
        middle = new Vector3f(left).mul(offset.x).fma(offset.y, up).fma(offset.z, forward);
    }

    /** x, y, z one after the other, as the game's path finder takes them */
    static KahluaTable spots(BaseVehicle vehicle) {
        Lying lying = new Lying(vehicle);
        if (lying.up.y < ON_ITS_ROOF) {
            lying.along(lying.left.x, lying.left.z);
            lying.along(-lying.left.x, -lying.left.z);
        } else {
            lying.along(lying.up.x, lying.up.z);
        }
        return lying.spots;
    }

    private void along(float x, float y) {
        float length = (float) Math.hypot(x, y);
        if (length < 0.01f) return;
        x /= length;
        y /= length;
        float far = reach(left, size.x, x, y) + reach(up, size.y, x, y) + reach(forward, size.z, x, y) + ROOM_FOR_A_PERSON;
        for (int i = -1; i <= 1; i++) {
            float beside = i * size.z / 4f;
            add(vehicle.getX() + middle.x + x * far - y * beside);
            add(vehicle.getY() + middle.z + y * far + x * beside);
            add((float) Math.floor(vehicle.getZ() + SINKS_IN));
        }
    }

    private void add(float value) {
        spots.rawset(spots.len() + 1, Double.valueOf(value));
    }

    private static float reach(Vector3f axis, float size, float x, float y) {
        return Math.abs(axis.x * x + axis.z * y) * size / 2f;
    }
}
