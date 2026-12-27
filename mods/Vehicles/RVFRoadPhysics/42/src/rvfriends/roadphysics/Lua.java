package rvfriends.roadphysics;

import java.lang.reflect.Method;
import se.krka.kahlua.integration.annotations.LuaMethod;
import se.krka.kahlua.vm.KahluaTable;
import zombie.Lua.LuaManager;
import zombie.characters.IsoPlayer;
import zombie.iso.IsoWorld;
import zombie.vehicles.BaseVehicle;

public final class Lua {
    private static final String TABLE = "RVFRoadPhysics";
    private static KahluaTable knownIn;

    static Object ask(String name, BaseVehicle vehicle) {
        Object function = function(name);
        if (function == null) return null;
        Object[] answer = LuaManager.caller.pcall(LuaManager.thread, function, vehicle);
        return answer.length > 1 && Boolean.TRUE.equals(answer[0]) ? answer[1] : null;
    }

    /** Forced by the game: joining a server can start Lua anew without the functions below. */
    static void keepKnown() {
        if (LuaManager.env == null || LuaManager.env == knownIn) return;
        knownIn = LuaManager.env;
        if (knownIn.rawget("RVFRoadPhysics_version") != null) return;
        for (Method method : Lua.class.getMethods()) {
            LuaMethod named = method.getAnnotation(LuaMethod.class);
            if (named != null) LuaManager.exposer.exposeGlobalClassFunction(knownIn, Lua.class, method, named.name());
        }
        Road.say("Lua had lost our functions and has them again");
    }

    static boolean listens() {
        return function("crashed") != null;
    }

    static void crashed(Watch watch) {
        Crash crash = watch.crash;
        KahluaTable t = LuaManager.platform.newTable();
        t.rawset("id", (double) crash.number);
        t.rawset("followUp", crash.followUp);
        t.rawset("dvLeft", (double) crash.blow.dvLeft);
        t.rawset("dvFront", (double) crash.blow.dvFront);
        t.rawset("dvUp", (double) crash.blow.dvUp);
        t.rawset("atLeft", (double) (crash.blow.atLeft / watch.impact.halfWide));
        t.rawset("atFront", (double) (crash.blow.atFront / watch.impact.halfLong));
        t.rawset("speed", (double) crash.blow.before);
        t.rawset("pulse", (double) crash.pulse);
        t.rawset("rolls", (double) crash.rolls);
        t.rawset("onWheels", crash.onItsWheels());
        t.rawset("hit", crash.hit.name().toLowerCase(java.util.Locale.ROOT));
        if (crash.other instanceof BaseVehicle other) {
            t.rawset("other", (double) other.getId());
            t.rawset("otherMass", (double) other.getMass());
        }
        LuaManager.caller.protectedCallVoid(LuaManager.thread, function("crashed"), watch.vehicle, t);
    }

    private static Object function(String name) {
        return LuaManager.env != null && LuaManager.env.rawget(TABLE) instanceof KahluaTable mod ? mod.rawget(name) : null;
    }

    @LuaMethod(name = "RVFRoadPhysics_version", global = true)
    public static String version() {
        return Main.VERSION;
    }

    /** Whether this part still runs: any error it can't put down to one car switches it off until the next start. */
    @LuaMethod(name = "RVFRoadPhysics_works", global = true)
    public static boolean works() {
        return Road.works();
    }

    /** How much the driver behind the keys helps: 0 not at all, 1 as much as possible. */
    @LuaMethod(name = "RVFRoadPhysics_setHelp", global = true)
    public static void setHelp(double help) {
        Road.help = (float) Math.max(0, Math.min(1, help));
    }

    @LuaMethod(name = "RVFRoadPhysics_switch", global = true)
    public static void switchParts(boolean driving, boolean crashes) {
        Road.driving = driving;
        Road.crashes = crashes;
        Figures.forget();
    }

    @LuaMethod(name = "RVFRoadPhysics_read", global = true)
    public static KahluaTable read(BaseVehicle vehicle) {
        Rig rig = vehicle == null ? null : Road.rig(vehicle);
        if (rig == null || !rig.ours) return null;
        KahluaTable t = LuaManager.platform.newTable();
        t.rawset("speed", (double) rig.drive.vFront);
        t.rawset("sideways", (double) rig.drive.vLeft);
        t.rawset("steer", Math.toDegrees(rig.drive.steer));
        t.rawset("gas", (double) rig.hands.gas);
        t.rawset("brake", (double) rig.hands.brake);
        t.rawset("push", (double) rig.drive.push);
        t.rawset("mass", (double) rig.car.mass);
        t.rawset("height", (double) rig.car.height);
        t.rawset("fourByFour", rig.car.drivesFront && rig.car.drivesRear);
        if (rig.power != null) {
            t.rawset("gear", (double) rig.power.gear);
            t.rawset("rpm", (double) rig.power.rpm);
        }
        KahluaTable wheels = LuaManager.platform.newTable();
        for (int i = 0; i < 4; i++) {
            KahluaTable w = LuaManager.platform.newTable();
            w.rawset("ground", rig.drive.ground[i].name().toLowerCase(java.util.Locale.ROOT));
            w.rawset("rain", (double) rig.drive.rain[i]);
            w.rawset("snow", (double) rig.drive.snow[i]);
            w.rawset("ice", (double) rig.drive.ice[i]);
            w.rawset("grip", (double) rig.drive.peak[i]);
            w.rawset("load", (double) rig.drive.load[i]);
            w.rawset("used", (double) rig.drive.tires[i].used);
            wheels.rawset(i + 1, w);
        }
        t.rawset("wheels", wheels);
        return t;
    }

    @LuaMethod(name = "RVFRoadPhysics_raise", global = true)
    public static boolean raise(BaseVehicle vehicle, IsoPlayer by) {
        return vehicle != null && by != null && Road.raise(vehicle, by);
    }

    @LuaMethod(name = "RVFRoadPhysics_spots", global = true)
    public static KahluaTable spots(BaseVehicle vehicle) {
        return Lying.spots(vehicle);
    }

    /** state: kg the winch can pull, then carrier or load and front or x, y, z, and reels and by; nil takes the rope away. @return whether the rope is out here */
    @LuaMethod(name = "RVFRoadPhysics_winch", global = true)
    public static boolean winch(BaseVehicle truck, KahluaTable state) {
        return truck != null && Road.winch(truck, state);
    }

    /** What a rope that is out does now, with the ampere-seconds it took since the last call, or nil. */
    @LuaMethod(name = "RVFRoadPhysics_winchNow", global = true)
    public static KahluaTable winchNow(BaseVehicle truck) {
        Winch winch = truck == null ? null : Winch.of(truck);
        if (winch == null) return null;
        KahluaTable t = LuaManager.platform.newTable();
        t.rawset("length", (double) winch.cable.length);
        t.rawset("pull", (double) (winch.cable.tension / CarSpec.GRAVITY));
        t.rawset("still", (double) winch.still);
        t.rawset("home", winch.home);
        t.rawset("ampSeconds", (double) winch.ampSeconds);
        winch.ampSeconds = 0f;
        return t;
    }

    @LuaMethod(name = "RVFRoadPhysics_near", global = true)
    public static KahluaTable near(double x, double y, double squares) {
        KahluaTable list = LuaManager.platform.newTable();
        for (BaseVehicle other : IsoWorld.instance.currentCell.getVehicles()) {
            if (Math.hypot(other.getX() - x, other.getY() - y) <= squares) list.rawset(list.len() + 1, other);
        }
        return list;
    }

    private Lua() {}
}
