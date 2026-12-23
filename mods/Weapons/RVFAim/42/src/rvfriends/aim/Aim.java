package rvfriends.aim;

import java.util.Random;

import viewpoint.core.View;
import viewpoint.input.Look;
import viewpoint.render.FrameContext;
import viewpoint.render.ModelDraws;
import zombie.GameTime;
import zombie.characters.IsoGameCharacter;
import zombie.characters.IsoPlayer;
import zombie.characters.component.CharacterInputComponent;
import zombie.characters.skills.PerkFactory.Perks;
import zombie.inventory.types.HandWeapon;
import zombie.scripting.objects.AmmoType;

/** What the patches call. Anything that goes wrong here ends this add-on and leaves the game and Viewpoint as they were. */
public final class Aim {
    private static final String TAG = "[RVFAim] ";
    private static final long WANDER_KEPT_NANOS = 3_000_000_000L;
    private static final long GUN_REMADE_NANOS = 300_000_000L;
    private static final Random chance = new Random();

    private static volatile boolean stopped;
    private static volatile double raised;
    private static volatile boolean sightsDrawn;
    private static volatile double drawnRight, drawnUp;
    private static volatile DrawnLine drawnLine;
    private static volatile double wanderRight, wanderUp;
    private static volatile long wanderNanos = System.nanoTime() - WANDER_KEPT_NANOS;

    static void loaded(String version) {
        if (stopped) return;
        try {
            say(version + " loaded: " + (Settings.ON.get() ? "on" : "off") + ", recoil " + Settings.feel() + ", handling "
                + Settings.handling());
        } catch (Throwable problem) {
            stop("loading", problem);
        }
    }

    static void say(String line) {
        System.out.println(TAG + line);
    }

    static void stop(String doing, Throwable problem) {
        if (stopped) return;
        stopped = true;
        raised = 0;
        sightsDrawn = false;
        say("off after an error while " + doing + ":");
        problem.printStackTrace(System.out);
    }

    static double raised() {
        return raised;
    }

    static boolean sightsAtEye() {
        return !stopped && sightsDrawn && raised >= 1;
    }

    static double drawnRight() {
        return drawnRight;
    }

    static double drawnUp() {
        return drawnUp;
    }

    private static boolean busy() {
        return !stopped && (raised > 0 || Trigger.raise);
    }

    // On the game's thread.

    public static void input(CharacterInputComponent input) {
        if (stopped) {
            Trigger.lower(input);
            return;
        }
        try {
            Trigger.update(input);
        } catch (Throwable problem) {
            stop("reading the aim button", problem);
        }
    }

    /** @return true when this shot's kick is ours to give */
    public static boolean shot(IsoGameCharacter shooter) {
        if (!busy() || shooter == null || shooter != IsoPlayer.players[0]) return false;
        try {
            HandWeapon weapon = shooter.getUseHandWeapon();
            if (weapon == null) return false;
            AmmoType ammo = weapon.getAmmoType();
            Cartridge cartridge = Cartridge.namedOrNull(ammo == null ? null : ammo.getItemKey());
            if (cartridge == null) {
                cartridge = Cartridge.guess(weapon.getProjectileCount(), weapon.isTwoHandWeapon(), weapon.getMaxDamage());
            }
            boolean stock = weapon.isTwoHandWeapon();
            double climb = cartridge.climb(weapon.getActualWeight(), stock) * steadied(shooter.getPerkLevel(Perks.Aiming),
                shooter.getPerkLevel(Perks.Strength));
            recoil.add(Kick.of(System.nanoTime(), climb, stock, Settings.feel(), 2 * chance.nextDouble() - 1));
            if (Settings.LOG.get()) Trace.shot(weapon.getFullType(), cartridge, climb, raised, drawnRight, drawnUp);
            return true;
        } catch (Throwable problem) {
            stop("giving a shot its kick", problem);
            return false;
        }
    }

    /** The game's own shares for skill and strength in a gun's recoil delay, with 5 of each as 1. */
    static double steadied(int aiming, int strength) {
        return (1 - aiming / 40.0) / (1 - 5 / 40.0) * (1 - (2 * strength - 10) / 40.0);
    }

    /** The end of the line that Viewpoint sends the player's shot along. */
    public static void shotWentTo(double east, double south, double up) {
        DrawnLine drawn = drawnLine;
        if (stopped || drawn == null || raised <= 0) return;
        try {
            Trace.shotWentTo(east, south, up, drawn);
        } catch (Throwable problem) {
            stop("comparing a shot with the sights", problem);
        }
    }

    public static double swayRight(double viewpoints) {
        if (stopped) return viewpoints;
        wanderRight = viewpoints;
        wanderNanos = System.nanoTime();
        return sightsDrawn ? drawnRight : viewpoints;
    }

    public static double swayUp(double viewpoints) {
        if (stopped) return viewpoints;
        wanderUp = viewpoints;
        return sightsDrawn ? drawnUp : viewpoints;
    }

    public static void crosshair() {
        if (busy()) View.crosshairShown = false;
    }

    public static boolean ringHidden(boolean viewpoints) {
        return viewpoints || busy();
    }

    /** Viewpoint asks once an update, in radians from the bottom of the view to its top, and blends the answers for each drawn frame. */
    public static float fieldOfView(float viewpoints) {
        double up = raised;
        if (stopped || up <= 0 || View.thirdPerson || !Settings.ON.get()) return viewpoints;
        return Zoom.narrowed(viewpoints, 1 + (Settings.ZOOM.get() - 1) * Carry.eased(up));
    }

    // On the thread that draws.

    private static final Recoil recoil = new Recoil();
    private static final Carry carry = new Carry();
    private static long frameNanos;
    private static float lastYaw, lastPitch, givenYaw, givenPitch;
    private static boolean idle = true, gunReady, raising;
    private static long gunSeenNanos;

    public static void beforeFrame() {
        if (stopped || idle && !Trigger.raise && recoil.resting()) return;
        try {
            long now = System.nanoTime();
            step(now);
            Trace.spent(System.nanoTime() - now);
        } catch (Throwable problem) {
            stop("moving the gun and the view", problem);
        }
    }

    private static void step(long now) {
        boolean paused = GameTime.isGamePaused();
        double seconds = idle ? 0 : (now - frameNanos) * 1e-9;
        if (paused || !(seconds >= 0) || seconds > Recoil.LONGEST_STEP) seconds = 0;
        frameNanos = now;
        float yaw = Look.yaw, pitch = Look.pitch;
        boolean looking = Look.looking();
        float across = idle || !looking ? 0 : Look.wrap(yaw - lastYaw - givenYaw), up = idle || !looking ? 0 : pitch - lastPitch - givenPitch;
        lastYaw = yaw;
        lastPitch = pitch;
        recoil.playerTurned(up, across);
        recoil.advance(now, paused, Settings.feel());
        givenYaw = looking ? recoil.turnAcross() : 0;
        givenPitch = looking ? recoil.turnUp() : 0;
        if (givenYaw != 0 || givenPitch != 0) Look.nudge(givenYaw, givenPitch);

        boolean gunplay = now - wanderNanos < WANDER_KEPT_NANOS;
        boolean raise = Trigger.raise && gunReady && gunplay;
        if (raising && !raise && Trigger.raise && Settings.LOG.get()) say("lowering: gun drawn " + gunReady + ", Viewpoint aiming " + gunplay);
        raising = raise;
        carry.advance(seconds, raise, Trigger.raiseSeconds, Trigger.moving, Settings.handling(), across, up, wanderRight, wanderUp);
        raised = carry.raised();
        Trace.frame(seconds, raised, recoil);
        idle = !Trigger.raise && carry.raised() == 0 && recoil.resting();
        if (idle) {
            carry.rest();
            sightsDrawn = false;
            Dot.hide();
        }
    }

    public static void armsTurned(ModelDraws source, ModelDraws drawn) {
        if (stopped || idle && !Trigger.raise) return;
        long began = System.nanoTime();
        try {
            boolean ownEyes = View.enabled && !View.thirdPerson;
            boolean held = ownEyes && source.arms.first >= 0 && source.arms.bones.length > 0 && source.arms.heldCount > 0;
            GunModel.Line line = held ? GunModel.inHand(source) : null;
            if (line != null) gunSeenNanos = began;
            else if (ownEyes && carry.raised() > 0 && !GunModel.refused() && began - gunSeenNanos < GUN_REMADE_NANOS) return;
            gunReady = line != null;
            boolean drawnUpToEye = gunReady && carry.raised() > 0
                && HeldGun.draw(source, drawn, line, carry, recoil, Trigger.twoHanded);
            if (drawnUpToEye) {
                drawnRight = HeldGun.pointsRight;
                drawnUp = HeldGun.pointsUp;
            }
            sightsDrawn = drawnUpToEye;
            drawnLine = drawnUpToEye && Settings.LOG.get()
                ? new DrawnLine(HeldGun.overFront, HeldGun.barrel(), carry.raised(), began) : null;
            if (!gunReady && carry.raised() > 0) {
                if (Settings.LOG.get()) say("sights dropped: gun drawn " + held + ", own eyes " + ownEyes + ", gun refused " + GunModel.refused());
                carry.rest();
                raised = 0;
            }
        } catch (Throwable problem) {
            stop("placing the gun", problem);
        }
        Trace.spent(System.nanoTime() - began);
    }

    public static void frameDrawn(FrameContext frame) {
        if (stopped || !Dot.wanted()) return;
        long began = System.nanoTime();
        try {
            Dot.draw(frame);
        } catch (Throwable problem) {
            stop("drawing the red dot", problem);
        }
        Trace.spent(System.nanoTime() - began);
    }

    private Aim() {}
}
