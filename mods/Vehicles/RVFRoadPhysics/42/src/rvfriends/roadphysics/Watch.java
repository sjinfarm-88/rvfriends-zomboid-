package rvfriends.roadphysics;

import org.joml.Vector3f;
import zombie.vehicles.BaseVehicle;

final class Watch {
    private static final float BETWEEN_SOUNDS = 0.6f;

    final BaseVehicle vehicle;
    final Impact impact;
    final Crash crash = new Crash();
    final Vector3f left = new Vector3f(1, 0, 0);
    final Vector3f up = new Vector3f(0, 1, 0);
    /** Pushes since the last frame that nobody has explained yet. */
    final Blow waiting = new Blow();
    long lastFrame;
    private float sinceSound = BETWEEN_SOUNDS;

    Watch(BaseVehicle vehicle) {
        this.vehicle = vehicle;
        Vector3f size = vehicle.getScript().getExtents();
        impact = new Impact(size.x, size.z);
    }

    /** @param rig the driving part when the car rides on our tires, whose push isn't a blow */
    void step(Motion now, Rig rig, float dt) {
        float share = rig == null ? 0f : dt / rig.car.mass;
        float x = rig == null ? 0f : rig.drive.force.x * share;
        float height = rig == null ? 0f : rig.drive.force.y * share;
        float y = rig == null ? 0f : rig.drive.force.z * share;
        if (impact.step(now.turn, now.vx, now.vUp, now.vy, x, height, y, dt)) waiting.add(impact.felt);
        now.turn.transform(left.set(1, 0, 0));
        now.turn.transform(up.set(0, 1, 0));
    }

    boolean frame(Iterable<Watch> near, float dt) {
        sinceSound += dt;
        if (!waiting.none()) {
            Obstacle what = Obstacle.find(this, near);
            if (what != null) crash.blow(waiting, what.kind(), what.vehicle());
            waiting.clear();
        }
        return crash.step(left, up, dt);
    }

    boolean mayBeHeard() {
        if (sinceSound < BETWEEN_SOUNDS) return false;
        sinceSound = 0f;
        return true;
    }
}
