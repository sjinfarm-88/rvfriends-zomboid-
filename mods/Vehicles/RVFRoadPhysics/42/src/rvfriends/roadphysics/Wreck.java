package rvfriends.roadphysics;

import java.util.IdentityHashMap;
import java.util.Map;
import zombie.core.physics.Bullet;
import zombie.iso.IsoGridSquare;
import zombie.vehicles.BaseVehicle;

/** Forced by the game: it glues every burnt wreck to the road, once in each frame. */
final class Wreck {
    private static final float STOREY = 2.44949f;
    private static final float SINKS_IN = 0.1f;
    private static final float FREE = 100000f;
    private static final float ON_ROAD = 0.5f;
    private static final float ON_SOFT_GROUND = 0.6f;
    private static final float ON_SNOW = 0.3f;
    private static final Map<BaseVehicle, Wreck> LOOSE = new IdentityHashMap<>();

    private final BaseVehicle vehicle;
    private final Skid skid;
    private final Rest rest = new Rest();
    private float floor;
    private float rubs;
    private boolean onLevelGround;
    private boolean wanted;

    private Wreck(BaseVehicle vehicle) {
        this.vehicle = vehicle;
        skid = new Skid(vehicle.getScript().getExtents(), vehicle.getScript().getCenterOfMassOffset());
    }

    static boolean is(BaseVehicle vehicle) {
        return vehicle.getScript().getWheelCount() == 0;
    }

    static void loosen(BaseVehicle vehicle) {
        Wreck wreck = LOOSE.get(vehicle);
        if (wreck == null) {
            LOOSE.put(vehicle, wreck = new Wreck(vehicle));
            wreck.look();
        }
        wreck.wanted = true;
    }

    static void frameBegins() {
        LOOSE.values().removeIf(wreck -> !wreck.wanted && !wreck.stillMoves());
        for (Wreck wreck : LOOSE.values()) {
            wreck.look();
            wreck.wanted = false;
        }
    }

    static boolean any() {
        return !LOOSE.isEmpty();
    }

    static void step(Motion motion, float dt) {
        for (Wreck wreck : LOOSE.values()) wreck.slide(motion, dt);
    }

    static void forget() {
        LOOSE.clear();
    }

    private boolean stillMoves() {
        return vehicle.getController() != null && vehicle.isPhysicsActive() && Road.ours(vehicle) && !rest.lies();
    }

    private void look() {
        IsoGridSquare under = Weather.square(vehicle.getX(), vehicle.getY(), vehicle.getZ() + SINKS_IN);
        onLevelGround = under != null && !under.hasSlopedSurface();
        floor = (float) Math.floor(vehicle.getZ() + SINKS_IN) * STOREY;
        rubs = Weather.snow(under) ? ON_SNOW : Weather.ground(under) == Ground.ASPHALT ? ON_ROAD : ON_SOFT_GROUND;
        if (vehicle.isPhysicsActive()) Bullet.setVehicleVelocityMultiplier(vehicle.vehicleId, FREE, 1f);
    }

    private void slide(Motion now, float dt) {
        if (vehicle.getController() == null || !vehicle.isPhysicsActive() || !now.read(vehicle.vehicleId)) {
            skid.forget();
            return;
        }
        rest.step(now.vx, now.vUp, now.vy, dt);
        if (!onLevelGround) {
            skid.forget();
            return;
        }
        skid.step(now.turn, now.height - floor, now.vx, now.vUp, now.vy, vehicle.getFudgedMass(), rubs, dt);
        Bullet.applyCentralForceToVehicle(vehicle.vehicleId, skid.force.x, skid.force.y, skid.force.z);
        Bullet.applyTorqueToVehicle(vehicle.vehicleId, skid.torque.x, skid.torque.y, skid.torque.z);
    }
}
