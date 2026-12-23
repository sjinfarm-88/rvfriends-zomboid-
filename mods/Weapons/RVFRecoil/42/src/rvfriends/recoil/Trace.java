package rvfriends.recoil;

import java.util.Locale;

import zombie.inventory.types.HandWeapon;

/** With "Write every shot to the log" on: one line per shot of the player's, and one when the aim has settled again. */
final class Trace {
    private static int kicks, frames;
    private static double pitchAtFirstKick, turnedUp, turnedBack, movedByPlayer, slowestFrame, seconds;

    static synchronized void kick(HandWeapon gun, boolean sightsUp, double recoilDelay, boolean rapidFire, double drift,
            double climb, double pitchNow) {
        if (!Settings.LOG.get()) return;
        if (kicks++ == 0) pitchAtFirstKick = pitchNow;
        SteadyRecoil.say(String.format(Locale.ROOT,
            "kick %.2f up, %.2f sideways (%s, %s, recoil delay %.0f in its script and parts, %d on the gun now%s)",
            climb, drift, gun.getFullType(), sightsUp ? "sights up" : "from the hip", recoilDelay, gun.getRecoilDelay(),
            rapidFire ? ", rapid fire" : ""));
    }

    static void noKick(String missing) {
        if (Settings.LOG.get()) SteadyRecoil.say("no kick: " + missing);
    }

    static synchronized void frame(double frameSeconds, double turnPitch, double movedPitch) {
        if (kicks == 0) return;
        frames++;
        seconds += frameSeconds;
        slowestFrame = Math.max(slowestFrame, frameSeconds);
        if (turnPitch > 0) turnedUp += turnPitch;
        else turnedBack -= turnPitch;
        movedByPlayer += movedPitch;
    }

    static synchronized void settled(double pitchNow) {
        if (kicks == 0) return;
        SteadyRecoil.say(String.format(Locale.ROOT,
            "settled after %d kick(s): turned the aim %.2f up and %.2f back in %.2f s (%d frames, slowest %.0f ms); "
                + "the view went from %.2f to %.2f, of which %.2f was the player",
            kicks, turnedUp, turnedBack, seconds, frames, slowestFrame * 1000, pitchAtFirstKick, pitchNow, movedByPlayer));
        kicks = frames = 0;
        turnedUp = turnedBack = movedByPlayer = slowestFrame = seconds = 0;
    }

    private Trace() {}
}
