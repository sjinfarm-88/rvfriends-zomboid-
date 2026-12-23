package rvfriends.roadworthy;

import se.krka.kahlua.integration.annotations.LuaMethod;
import zombie.core.physics.CarController;
import zombie.vehicles.BaseVehicle;

public final class Lua {
    @LuaMethod(name = "RVFRoadworthy_setBrakes", global = true)
    public static void setBrakes(BaseVehicle vehicle, double pedal, double springs, double towed) {
        if (vehicle != null) Brakes.set(vehicle, (float) pedal, (float) springs, (float) towed);
    }

    @LuaMethod(name = "RVFRoadworthy_setLimit", global = true)
    public static void setLimit(BaseVehicle vehicle, double kmh) {
        if (vehicle != null) Brakes.limit(vehicle, (float) kmh);
    }

    /** True while the driver asks this vehicle to move, forward or back, from a keyboard or a controller. */
    @LuaMethod(name = "RVFRoadworthy_onThrottle", global = true)
    public static boolean onThrottle(BaseVehicle vehicle) {
        CarController car = vehicle == null ? null : vehicle.getController();
        return car != null && (car.isGas() || car.isGasR());
    }

    @LuaMethod(name = "RVFRoadworthy_brakesVersion", global = true)
    public static String version() {
        return Main.VERSION;
    }

    private Lua() {}
}
