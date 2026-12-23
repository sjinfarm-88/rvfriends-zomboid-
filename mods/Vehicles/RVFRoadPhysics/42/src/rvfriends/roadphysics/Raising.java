package rvfriends.roadphysics;

import java.util.ArrayList;
import java.util.List;
import org.joml.Vector3f;
import zombie.characters.IsoPlayer;
import zombie.core.physics.Bullet;
import zombie.network.GameClient;
import zombie.network.PacketTypes;
import zombie.network.packets.INetworkPacket;
import zombie.vehicles.BaseVehicle;

/** Rolled cars that people here are putting back on their wheels. */
final class Raising {
    private static final List<Raising> GOING = new ArrayList<>();

    private final BaseVehicle vehicle;
    private final Heave heave;
    private boolean done;

    private Raising(BaseVehicle vehicle, IsoPlayer by) {
        this.vehicle = vehicle;
        heave = new Heave(vehicle.getFudgedMass(), vehicle.getScript().getExtents().x, vehicle.getX() - by.getX(), vehicle.getY() - by.getY());
    }

    /** On a server this machine first takes the car over, as the game does when a player bumps into a parked one. */
    static boolean begin(BaseVehicle vehicle, IsoPlayer by) {
        if (vehicle.getController() == null || vehicle.getDriver() != null || has(vehicle)) return false;
        if (GameClient.client) {
            INetworkPacket.send(PacketTypes.PacketType.VehicleCollide, vehicle, by, true);
            vehicle.authorizationClientCollide(by);
        }
        vehicle.setPhysicsActive(true);
        GOING.add(new Raising(vehicle, by));
        return true;
    }

    static boolean any() {
        return !GOING.isEmpty();
    }

    static boolean has(BaseVehicle vehicle) {
        for (Raising raising : GOING) if (raising.vehicle == vehicle) return true;
        return false;
    }

    static void frame() {
        for (Raising raising : GOING) if (raising.vehicle.getController() != null) raising.vehicle.setPhysicsActive(true);
    }

    static void step(Motion motion, float dt) {
        for (Raising raising : GOING) raising.push(motion, dt);
    }

    static void finish() {
        for (Raising raising : GOING) if (raising.done && raising.heave.worked()) Noise.landing(raising.vehicle);
        GOING.removeIf(raising -> raising.done);
    }

    static void forget() {
        GOING.clear();
    }

    private void push(Motion motion, float dt) {
        if (done) return;
        done = vehicle.getController() == null || !Road.ours(vehicle) || !motion.read(vehicle.vehicleId) || !heave.step(motion.turn, dt);
        Vector3f torque = heave.torque;
        if (!done) Bullet.applyTorqueToVehicle(vehicle.vehicleId, torque.x, torque.y, torque.z);
    }
}
