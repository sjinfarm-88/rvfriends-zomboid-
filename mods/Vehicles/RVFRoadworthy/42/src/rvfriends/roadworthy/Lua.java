package rvfriends.roadworthy;

import se.krka.kahlua.integration.annotations.LuaMethod;
import zombie.core.physics.CarController;
import zombie.iso.IsoLightSource;
import zombie.vehicles.BaseVehicle;

public final class Lua {
    @LuaMethod(name = "RVFRW_setBrakes", global = true)
    public static void setBrakes(BaseVehicle vehicle, double pedal, double springs, double towed) {
        if (vehicle != null) Brakes.set(vehicle, (float) pedal, (float) springs, (float) towed);
    }

    @LuaMethod(name = "RVFRW_setLimit", global = true)
    public static void setLimit(BaseVehicle vehicle, double kmh) {
        if (vehicle != null) Brakes.limit(vehicle, (float) kmh);
    }

    @LuaMethod(name = "RVFRW_setRaised", global = true)
    public static void setRaised(BaseVehicle vehicle, double height) {
        if (vehicle != null) Raise.set(vehicle, (float) height);
    }

    /** Where on its square and how high above the floor this lamp shines in Viewpoint, in squares. */
    @LuaMethod(name = "RVFRW_placeLamp", global = true)
    public static void placeLamp(IsoLightSource light, double x, double y, double rise) {
        if (light != null) Lamps.put(light, (float) x, (float) y, (float) rise);
    }

    /** True while the driver asks this vehicle to move, forward or back, from a keyboard or a controller. */
    @LuaMethod(name = "RVFRW_onThrottle", global = true)
    public static boolean onThrottle(BaseVehicle vehicle) {
        CarController car = vehicle == null ? null : vehicle.getController();
        return car != null && (car.isGas() || car.isGasR());
    }

    @LuaMethod(name = "RVFRW_brakesVersion", global = true)
    public static String version() {
        return Main.VERSION;
    }

    private Lua() {}
}
