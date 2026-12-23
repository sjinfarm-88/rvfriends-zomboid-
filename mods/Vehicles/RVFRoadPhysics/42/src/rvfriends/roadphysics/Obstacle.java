package rvfriends.roadphysics;

import org.joml.Vector3f;
import zombie.iso.IsoGridSquare;
import zombie.vehicles.BaseVehicle;

/** What stands where a vehicle was hit. */
record Obstacle(Crash.Hit kind, BaseVehicle vehicle) {
    private static final float REACH = 0.5f;
    private static final Vector3f place = new Vector3f();
    private static final Vector3f local = new Vector3f();

    /** @return null when there is nothing to hit, such as when a zombie or a low fence slowed the vehicle down */
    static Obstacle find(Watch hit, Iterable<Watch> near) {
        BaseVehicle car = hit.vehicle;
        Blow blow = hit.waiting;
        float flat = (float) Math.hypot(blow.dvLeft, blow.dvFront);
        Vector3f middle = car.getScript().getCenterOfMassOffset();
        float left = blow.atLeft - (flat > 0f ? blow.dvLeft / flat * REACH : 0f);
        float front = blow.atFront - (flat > 0f ? blow.dvFront / flat * REACH : 0f);
        car.getWorldPos(middle.x + left, middle.y, middle.z + front, place);

        for (Watch other : near) {
            if (other != hit && other.vehicle.getVehicleTowedBy() != car && car.getVehicleTowedBy() != other.vehicle && holds(other, place)) {
                return new Obstacle(Crash.Hit.VEHICLE, other.vehicle);
            }
        }
        if (!car.jniIsCollide) return null;
        if (hit.up.y < 0.6f || Math.abs(blow.dvUp) > 2f * flat) return new Obstacle(Crash.Hit.GROUND, null);
        return new Obstacle(tree(place) ? Crash.Hit.TREE : Crash.Hit.WALL, null);
    }

    private static boolean holds(Watch other, Vector3f world) {
        Vector3f middle = other.vehicle.getScript().getCenterOfMassOffset();
        other.vehicle.getLocalPos(world.x, world.y, world.z, local);
        return Math.abs(local.x - middle.x) < other.impact.halfWide + REACH && Math.abs(local.z - middle.z) < other.impact.halfLong + REACH;
    }

    private static boolean tree(Vector3f world) {
        for (int dy = -1; dy <= 1; dy++) {
            for (int dx = -1; dx <= 1; dx++) {
                IsoGridSquare square = Weather.square(world.x + dx, world.y + dy, world.z);
                if (square != null && square.HasTree() && Math.hypot(square.getX() + 0.5f - world.x, square.getY() + 0.5f - world.y) < 1.4f) return true;
            }
        }
        return false;
    }
}
