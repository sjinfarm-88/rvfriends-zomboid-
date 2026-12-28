package rvfriends.drivingview;

import java.util.Locale;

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
            if (!LeftOut.has(before, vehicle)) DrivingView.say("the camera is inside towed vehicle " + vehicle + ": left out of the picture, shadow kept");
        }
        for (int vehicle : before) {
            if (!LeftOut.has(now, vehicle)) DrivingView.say("towed vehicle " + vehicle + " is back in the picture");
        }
    }

    static void seeThrough(float before, float open) {
        if (before == open || !Settings.LOG.get()) return;
        if (before == 0f) DrivingView.say("see-through opening: what you tow is between the camera and your vehicle");
        else if (open == 0f) DrivingView.say("see-through closed");
        else if (open == 1f) DrivingView.say(String.format(Locale.ROOT, "see-through open, %.2f wide", Settings.SEE_THROUGH_WIDTH.get()));
    }

    private static boolean glassTold;
    private static long longestStep, gettingReady;

    static void glassReady(long took) {
        gettingReady = took;
    }

    static void noGlass() {
        glassTold = false;
        longestStep = 0;
    }

    static void glass(Box body, long took) {
        if (glassTold) return;
        longestStep = Math.max(longestStep, took);
        if (body == null) return;
        glassTold = true;
        if (Settings.LOG.get()) DrivingView.say(String.format(Locale.ROOT, "faint glass round %s; its longest step held a frame for %.1f ms, "
            + "getting ready ahead of time one for %.1f ms", body, longestStep / 1e6, gettingReady / 1e6));
    }

    private Trace() {}
}
