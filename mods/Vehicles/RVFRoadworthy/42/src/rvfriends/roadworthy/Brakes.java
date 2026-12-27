package rvfriends.roadworthy;

import java.util.Collections;
import java.util.Map;
import java.util.WeakHashMap;
import zombie.core.physics.Bullet;
import zombie.core.physics.CarController;
import zombie.network.GameServer;
import zombie.vehicles.BaseVehicle;

public final class Brakes {
    static final float SPRING_SHARE = 1.5f;
    static final float LOCKED = 0.9f;

    record State(float pedal, float springs, float towed) {}

    private static final Map<BaseVehicle, State> STATES = Collections.synchronizedMap(new WeakHashMap<>());

    private static final Map<BaseVehicle, Float> LIMITS = Collections.synchronizedMap(new WeakHashMap<>());


    static void limit(BaseVehicle vehicle, float kmh) {
        if (kmh <= 0f) LIMITS.remove(vehicle);
        else LIMITS.put(vehicle, kmh);
    }

    static float share(float speed, float limit) {
        return Math.max(0f, Math.min(1f, (limit - Math.abs(speed)) / (limit * 0.25f)));
    }

    public static void limited(CarController car) {
        BaseVehicle vehicle = car.vehicleObject;
        Float limit = LIMITS.get(vehicle);
        if (limit == null || GameServer.server || vehicle.getVehicleTowedBy() != null || vehicle.getDriver() == null) return;
        float share = share(vehicle.getCurrentSpeedKmHour(), limit);
        if (share >= 1f || car.engineForce == 0f) return;
        car.engineForce *= share;
        Bullet.controlVehicle(vehicle.vehicleId, car.engineForce, car.brakingForce, car.getVehicleSteering());
    }


    static void set(BaseVehicle vehicle, float pedal, float springs, float towed) {
        if (pedal == 1f && springs == 0f && towed == 0f) STATES.remove(vehicle);
        else STATES.put(vehicle, new State(pedal, springs, towed));
    }

    public static void pedalPressed(CarController car) {
        State state = STATES.get(car.vehicleObject);
        if (state != null) car.brakingForce *= state.pedal;
    }

    public static void driven(CarController car) {
        BaseVehicle vehicle = car.vehicleObject;
        State state = STATES.get(vehicle);
        if (state == null || state.springs <= 0f || GameServer.server) return;
        if (vehicle.getVehicleTowedBy() != null || vehicle.getDriver() == null || vehicle.getScript().getWheelCount() == 0) return;
        float hold = state.springs * SPRING_SHARE * vehicle.getBrakingForce();
        car.engineForce = state.springs >= LOCKED ? 0f : car.engineForce * (1f - state.springs);
        car.brakingForce = Math.max(car.brakingForce, hold);
        Bullet.controlVehicle(vehicle.vehicleId, car.engineForce, car.brakingForce, car.getVehicleSteering());
    }

    public static void towed(CarController car) {
        BaseVehicle trailer = car.vehicleObject;
        State state = STATES.get(trailer);
        BaseVehicle tower = trailer.getVehicleTowedBy();
        if (state == null || tower == null || GameServer.server || trailer.getScript().getWheelCount() == 0) return;
        CarController front = tower.getController();
        if (front == null) return;
        float size = share(trailer, tower);
        float pedal = front.isBreak() ? front.brakingForce * size * state.towed : 0f;
        float hold = state.springs * SPRING_SHARE * tower.getBrakingForce() * size;
        float brake = Math.max(pedal, hold);
        if (brake <= car.brakingForce) return;
        car.engineForce = 0f;
        car.brakingForce = brake;
        Bullet.controlVehicle(trailer.vehicleId, 0f, brake, car.getVehicleSteering());
    }


    static float share(BaseVehicle trailer, BaseVehicle tower) {
        return sharePerWheel(trailer.getInitialMass(), trailer.getScript().getWheelCount(),
            tower.getInitialMass(), tower.getScript().getWheelCount());
    }

    static float sharePerWheel(float trailerMass, int trailerWheels, float towerMass, int towerWheels) {
        if (towerMass <= 0f || trailerWheels <= 0) return 0f;
        return trailerMass / towerMass * towerWheels / trailerWheels;
    }

    private Brakes() {}
}
