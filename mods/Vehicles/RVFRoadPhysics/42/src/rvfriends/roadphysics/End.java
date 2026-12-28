package rvfriends.roadphysics;

import org.joml.Vector3f;
import zombie.core.physics.Bullet;

/** Forced by the game: places in its physics library are x, height, y. */
final class End {
    final Vector3f at = new Vector3f();
    float mass;
    private final Vector3f speed = new Vector3f();
    private final Vector3f arm = new Vector3f();
    private final Vector3f push = new Vector3f();
    private int vehicleId;

    boolean read(Motion motion, int id, Vector3f spot, Vector3f middle, float kg) {
        if (!motion.read(id)) return false;
        vehicleId = id;
        mass = kg;
        motion.turn.transform(at.set(spot)).add(motion.x, motion.height, motion.y);
        motion.turn.transform(arm.set(spot).sub(middle));
        speed.set(motion.vx, 0f, motion.vy);
        return true;
    }

    void fixed(Vector3f place) {
        at.set(place);
        speed.zero();
        mass = Float.POSITIVE_INFINITY;
    }

    float closing(End other, Vector3f toMe) {
        return (other.speed.x - speed.x) * toMe.x + (other.speed.z - speed.z) * toMe.z;
    }

    float sideways(End other, Vector3f toMe) {
        return Math.abs((other.speed.x - speed.x) * toMe.z - (other.speed.z - speed.z) * toMe.x);
    }

    void pull(Vector3f force, float share) {
        push.set(force).mul(share);
        arm.cross(push, arm);
        Bullet.applyCentralForceToVehicle(vehicleId, push.x, push.y, push.z);
        Bullet.applyTorqueToVehicle(vehicleId, arm.x, arm.y, arm.z);
    }
}
