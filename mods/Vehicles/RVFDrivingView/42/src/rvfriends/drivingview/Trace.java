package rvfriends.drivingview;

import java.util.Locale;

/** With "Write what the driving view does to the log" on: one line whenever something changes. */
final class Trace {
    static void seated(String vehicle, float height, String from) {
        if (Settings.LOG.get()) DrivingView.say(String.format(Locale.ROOT, "seat height %.2f in %s (%s)", height, vehicle, from));
    }

    static void keptSeat(String vehicle, float height) {
        if (Settings.LOG.get()) DrivingView.say(String.format(Locale.ROOT, "kept seat height %.2f for %s", height, vehicle));
    }

    static void lookBack(boolean on, int side) {
        if (Settings.LOG.get()) DrivingView.say(!on ? "look-back off" : side == LookBack.LEFT ? "look-back on, left side" : "look-back on, right side");
    }

    static void towed(Box[] before, Box[] now) {
        if (before.length == now.length || !Settings.LOG.get()) return;
        StringBuilder sizes = new StringBuilder();
        for (Box box : now) sizes.append(sizes.length() == 0 ? ": " : ", ").append(box);
        DrivingView.say(now.length + " towed vehicle(s) drawn in third person" + sizes);
    }

    static void leftOut(int[] before, int[] now) {
        if (!Settings.LOG.get()) return;
        for (int vehicle : now) {
            if (!contains(before, vehicle)) DrivingView.say("the camera is inside towed vehicle " + vehicle + ": left out of the picture, shadow kept");
        }
        for (int vehicle : before) {
            if (!contains(now, vehicle)) DrivingView.say("towed vehicle " + vehicle + " is back in the picture");
        }
    }

    private static boolean contains(int[] vehicles, int vehicle) {
        for (int each : vehicles) if (each == vehicle) return true;
        return false;
    }

    static void seeThrough(float before, float open) {
        if (before == open || !Settings.LOG.get()) return;
        if (before == 0f) DrivingView.say("see-through opening: what you tow is between the camera and your vehicle");
        else if (open == 0f) DrivingView.say("see-through closed");
        else if (open == 1f) DrivingView.say(String.format(Locale.ROOT, "see-through open, %.2f wide", Settings.SEE_THROUGH_WIDTH.get()));
    }

    private Trace() {}
}
