package rvfriends.recoil;

import java.lang.reflect.InvocationTargetException;
import java.util.Random;

import viewpoint.core.View;
import viewpoint.input.Look;
import zombie.GameTime;
import zombie.characters.IsoGameCharacter;
import zombie.characters.IsoPlayer;
import zombie.characters.skills.PerkFactory;
import zombie.inventory.InventoryItem;
import zombie.inventory.types.HandWeapon;
import zombie.inventory.types.WeaponPart;
import zombie.scripting.objects.Item;

/** Recoil for the player's own shots: the kick turns Viewpoint's look, so gun, sights and bullet go with it. */
public final class SteadyRecoil {
    private static final String TAG = "[RVFriendsRecoil] ";
    private static final long CHECK_SETTING_EVERY_NANOS = 1_000_000_000L;
    private static final float STEEPEST_LOOK = (float) Math.toRadians(85);

    private static final Climb climb = new Climb();
    private static final Random random = new Random();
    private static volatile boolean stopped;

    private static boolean frameTimed, watchingLook;
    private static long frameNanos;
    private static long settingCheckedNanos = System.nanoTime() - CHECK_SETTING_EVERY_NANOS;
    private static float lookYawExpected, lookPitchExpected;

    static void loaded(String version) {
        try {
            say(version + " loaded: steady recoil is " + (Settings.ON.get() ? "on" : "off") + ", amount "
                + Settings.AMOUNT.get() + ", from the hip " + (Settings.FROM_THE_HIP.get() ? "too" : "not") + ".");
        } catch (Throwable problem) {
            stop("loading", problem);
        }
    }

    /** Runs on the game's main thread for every muzzle flash, other players' too. */
    public static void shot(IsoGameCharacter shooter) {
        if (stopped || shooter == null || shooter != IsoPlayer.players[0]) return;
        try {
            if (!Settings.ON.get()) return;
            HandWeapon gun = shooter.getUseHandWeapon();
            boolean sightsUp = gun != null && RecoilAndAds.sightsAreUp();
            String missing = gun == null ? "no gun in hand" : whatIsMissing(sightsUp);
            if (missing != null) {
                Trace.noKick(missing);
                return;
            }
            double recoilDelay = recoilDelayFromScript(gun);
            boolean rapidFire = Kick.rapidFire(gun.getFireMode());
            double fireModeShare = rapidFire ? Settings.RAPID_FIRE.get() : 1;
            double kick = Kick.climbDegrees(recoilDelay, shareOf(shooter, gun), fireModeShare) * Settings.AMOUNT.get();
            double up = Math.min(Climb.MOST_RISING, kick);
            if (!(up > 0)) return;
            double sideways = Kick.driftDegrees(up, random);
            climb.kick(sideways, up, Settings.SHARE_RETURNED.get());
            Trace.kick(gun, sightsUp, recoilDelay, rapidFire, sideways, up, Math.toDegrees(Look.pitch));
        } catch (Throwable problem) {
            stop("a shot", problem);
        }
    }

    private static String whatIsMissing(boolean sightsUp) throws ReflectiveOperationException {
        if (!View.enabled) return "Viewpoint's 3D view is off";
        if (!RecoilAndAds.isThere()) return "Recoil & ADS's sight call pvads.Sight.ray was not found";
        if (!RecoilAndAds.ownRecoilIsOff()) return "Recoil & ADS's own Recoil amount is not 0";
        if (!sightsUp && !Settings.FROM_THE_HIP.get()) return "the sights are not up, and recoil from the hip is off";
        return null;
    }

    /** Gunworks sets a gun's own recoil delay to 1 while it runs the fire rate, so the script's value is the one used. */
    private static double recoilDelayFromScript(HandWeapon gun) {
        Item script = gun.getScriptItem();
        if (script == null) return gun.getRecoilDelay();
        double delay = script.recoilDelay;
        for (WeaponPart part : gun.getAllWeaponParts()) delay += part.getRecoilDelay();
        return delay;
    }

    private static double shareOf(IsoGameCharacter shooter, HandWeapon gun) {
        InventoryItem otherHand = shooter.getSecondaryHandItem();
        boolean otherHandFull = shooter.getPrimaryHandItem() == gun && otherHand != null && otherHand != gun;
        int aiming = shooter.getPerkLevel(PerkFactory.Perks.Aiming);
        return Kick.shooterShare(aiming, shooter.getPerkLevel(PerkFactory.Perks.Strength), otherHandFull);
    }

    /** Runs on the render thread, the only one that writes the look. Viewpoint switches itself off for the session
     *  when anything is thrown while it draws, which is why everything is caught here. */
    public static void beforeLookIsRead() {
        if (stopped) return;
        try {
            frame(System.nanoTime());
        } catch (Throwable problem) {
            stop("a frame", problem);
        }
    }

    private static void frame(long now) throws ReflectiveOperationException {
        if (now - settingCheckedNanos >= CHECK_SETTING_EVERY_NANOS) {
            settingCheckedNanos = now;
            if (Settings.ON.get()) RecoilAndAds.keepOwnRecoilOff();
        }
        double seconds = frameTimed ? (now - frameNanos) * 1e-9 : 0;
        frameNanos = now;
        frameTimed = true;
        if (!climb.moving()) {
            watchingLook = false;
            return;
        }
        if (GameTime.isGamePaused()) {
            frameTimed = watchingLook = false;
            return;
        }

        float yaw = Look.yaw, pitch = Look.pitch;
        double movedYaw = watchingLook ? Math.toDegrees(Look.wrap(yaw - lookYawExpected)) : 0;
        double movedPitch = watchingLook ? Math.toDegrees(pitch - lookPitchExpected) : 0;
        watchingLook = climb.step(seconds, movedYaw, movedPitch);
        if (watchingLook) {
            lookYawExpected = Look.wrap(yaw + (float) Math.toRadians(climb.turnYaw));
            lookPitchExpected = pitch + (float) Math.toRadians(climb.turnPitch);
            Look.yaw = lookYawExpected;
            Look.pitch = Math.max(-STEEPEST_LOOK, Math.min(STEEPEST_LOOK, lookPitchExpected));
            Trace.frame(seconds, climb.turnPitch, movedPitch);
        }
        if (!climb.moving()) Trace.settled(Math.toDegrees(Look.pitch));
    }

    static void say(String line) {
        System.out.println(TAG + line);
    }

    private static void stop(String during, Throwable problem) {
        stopped = true;
        boolean wrapped = problem instanceof InvocationTargetException && problem.getCause() != null;
        Throwable cause = wrapped ? problem.getCause() : problem;
        say("switched off until the game restarts after a problem during " + during + ": " + cause);
        cause.printStackTrace(System.out);
    }

    private SteadyRecoil() {}
}
