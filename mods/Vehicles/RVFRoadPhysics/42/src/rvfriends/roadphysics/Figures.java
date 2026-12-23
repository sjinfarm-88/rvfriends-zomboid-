package rvfriends.roadphysics;

import java.util.IdentityHashMap;
import java.util.Map;
import se.krka.kahlua.vm.KahluaTable;
import zombie.Lua.LuaManager;
import zombie.vehicles.BaseVehicle;

/** The real figures of one kind of vehicle, as the Lua side hands them over (see Cars.lua). Real size, kg, m, Nm. */
final class Figures {
    private static final Map<KahluaTable, Figures> READ = new IdentityHashMap<>();

    final float kg;
    final float front;
    final float height;
    final float wheelbase;
    final float drag;
    final float grip;
    final float brakes;
    final float top;
    final boolean antilock;
    final String drives;
    final Engine engine;

    /** Null in a car whose weight we know but not its engine. */
    static final class Engine {
        final float[] rpm;
        final float[] nm;
        final float[] ratios;
        final float reverse;
        final float axle;
        final float best;
        final float idle;
        final float redline;
        final float tire;
        /** The game's own power figure that goes with this engine as new, 0 for the one in the car's script. */
        final float gamePower;
        final boolean automatic;

        private Engine(KahluaTable t) {
            rpm = list(t, "rpm");
            nm = list(t, "nm");
            ratios = list(t, "ratios");
            reverse = number(t, "reverse", 3f);
            axle = number(t, "axle", 3.5f);
            best = number(t, "best", 4000f);
            idle = number(t, "idle", 750f);
            redline = number(t, "redline", 5000f);
            tire = number(t, "tire", 0.33f);
            gamePower = number(t, "gamePower", 0f);
            automatic = Boolean.TRUE.equals(t.rawget("automatic"));
        }
    }

    private Figures(KahluaTable t) {
        kg = number(t, "kg", 0f);
        front = number(t, "front", 0.55f);
        height = number(t, "height", 0f);
        wheelbase = number(t, "wheelbase", 0f);
        drag = number(t, "drag", 0f);
        grip = number(t, "grip", 1f);
        brakes = number(t, "brakes", 1f);
        top = number(t, "top", 0f);
        antilock = Boolean.TRUE.equals(t.rawget("antilock"));
        drives = t.rawget("drives") instanceof String s ? s : "rear";
        engine = t.rawget("nm") == null ? null : new Engine(t);
    }

    static Figures of(BaseVehicle vehicle) {
        Object answer = Lua.ask("figures", vehicle);
        return answer instanceof KahluaTable t ? READ.computeIfAbsent(t, Figures::new) : null;
    }

    static float number(KahluaTable t, String key, float without) {
        return t.rawget(key) instanceof Double d ? d.floatValue() : without;
    }

    private static float[] list(KahluaTable t, String key) {
        if (!(t.rawget(key) instanceof KahluaTable values)) throw new IllegalArgumentException("no " + key + " in the figures of a car");
        float[] out = new float[values.len()];
        for (int i = 0; i < out.length; i++) out[i] = ((Double) values.rawget(i + 1)).floatValue();
        return out;
    }

    static void forget() {
        READ.clear();
    }
}
