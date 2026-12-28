package rvfriends.roadphysics;

import java.util.HashSet;
import java.util.IdentityHashMap;
import java.util.Map;
import java.util.Set;
import se.krka.kahlua.vm.KahluaTable;
import zombie.vehicles.BaseVehicle;

final class Figures {
    private static final Map<KahluaTable, Figures> READ = new IdentityHashMap<>();
    private static final Set<String> REFUSED = new HashSet<>();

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
        final float gamePower;
        final boolean automatic;

        private Engine(KahluaTable t) {
            rpm = list(t, "rpm", 0f, 30000f);
            nm = list(t, "nm", 0f, 50000f);
            ratios = list(t, "ratios", 0.05f, 100f);
            reverse = within(t, "reverse", 3f, 0.05f, 100f);
            axle = within(t, "axle", 3.5f, 0.05f, 100f);
            best = within(t, "best", 4000f, 1f, 30000f);
            idle = within(t, "idle", 750f, 1f, 30000f);
            redline = within(t, "redline", 5000f, idle + 1f, 30000f);
            tire = within(t, "tire", 0.33f, 0.05f, 3f);
            gamePower = known(t, "gamePower", 0f, Float.MAX_VALUE);
            curve();
            automatic = Boolean.TRUE.equals(t.rawget("automatic"));
        }

        private void curve() {
            if (rpm.length != nm.length) throw new IllegalArgumentException(rpm.length + " rpm for " + nm.length + " nm");
            float most = 0f;
            for (int i = 0; i < nm.length; i++) {
                most = Math.max(most, nm[i]);
                if (i > 0 && rpm[i] <= rpm[i - 1]) throw new IllegalArgumentException("rpm " + rpm[i] + " after " + rpm[i - 1]);
            }
            if (most == 0f) throw new IllegalArgumentException("an engine without torque");
        }
    }

    private Figures(KahluaTable t) {
        kg = known(t, "kg", 50f, 100000f);
        front = within(t, "front", 0.55f, 0.1f, 0.9f);
        height = known(t, "height", 0.05f, 2.5f);
        wheelbase = known(t, "wheelbase", 0.5f, 20f);
        drag = known(t, "drag", 0.05f, 50f);
        grip = within(t, "grip", 1f, 0.05f, 3f);
        brakes = within(t, "brakes", 1f, 0.05f, 5f);
        top = known(t, "top", 1f, 1000f);
        antilock = Boolean.TRUE.equals(t.rawget("antilock"));
        drives = t.rawget("drives") instanceof String s ? s : "rear";
        engine = t.rawget("nm") == null ? null : new Engine(t);
    }

    static Figures of(BaseVehicle vehicle) {
        if (!(Lua.ask("figures", vehicle) instanceof KahluaTable t)) return null;
        if (!READ.containsKey(t)) READ.put(t, read(t, vehicle));
        return READ.get(t);
    }

    private static Figures read(KahluaTable t, BaseVehicle vehicle) {
        try {
            return new Figures(t);
        } catch (IllegalArgumentException impossible) {
            String line = vehicle.getScriptName() + " drives without its figures, one of them can't be: " + impossible.getMessage();
            if (REFUSED.add(line)) Road.say(line);
            return null;
        }
    }

    private static float known(KahluaTable t, String key, float least, float most) {
        float given = number(t, key, 0f);
        return given == 0f ? 0f : check(key, given, least, most);
    }

    private static float within(KahluaTable t, String key, float without, float least, float most) {
        return check(key, number(t, key, without), least, most);
    }

    private static float check(String key, float given, float least, float most) {
        if (given >= least && given <= most) return given;
        throw new IllegalArgumentException(key + " " + given);
    }

    static float number(KahluaTable t, String key, float without) {
        return t.rawget(key) instanceof Double d ? d.floatValue() : without;
    }

    private static float[] list(KahluaTable t, String key, float least, float most) {
        if (!(t.rawget(key) instanceof KahluaTable values) || values.len() == 0) throw new IllegalArgumentException("no " + key);
        float[] out = new float[values.len()];
        for (int i = 0; i < out.length; i++) {
            float given = values.rawget(i + 1) instanceof Double d ? d.floatValue() : Float.NaN;
            out[i] = check(key + " " + (i + 1) + " is", given, least, most);
        }
        return out;
    }

    static void forget() {
        READ.clear();
    }
}
