package rvfriends.drivingview;

import org.joml.Matrix4f;
import org.joml.Vector3f;

import viewpoint.core.CameraShot;
import viewpoint.core.Frame;
import viewpoint.input.FreeCam;
import viewpoint.platform.GlProgram;
import zombie.characters.IsoGameCharacter;
import zombie.vehicles.BaseVehicle;

/** What the patches call. Viewpoint switches itself off for the session when anything is thrown while it takes or
 *  draws a frame, so a problem here ends this add-on instead and leaves Viewpoint as it is without it. */
public final class DrivingView {
    private static final String TAG = "[RVFriendsDrivingView] ";
    private static volatile boolean stopped;

    static void loaded(String version) {
        try {
            say(version + " loaded: see through what you tow is " + (Settings.SEE_THROUGH.get() ? "on" : "off")
                + ", width " + Settings.SEE_THROUGH_WIDTH.get() + "; the look-back key is set up when a game starts.");
        } catch (Throwable problem) {
            stop("loading", problem);
        }
    }

    // From here on: called on the game's main thread, as Viewpoint fills a frame.

    public static float seatHeight(String vehicle, float viewpointsOwn) {
        if (stopped) return viewpointsOwn;
        try {
            return viewpointsOwn + SeatHeight.raise(vehicle, System.nanoTime());
        } catch (Throwable problem) {
            stop("setting the seat height", problem);
            return viewpointsOwn;
        }
    }

    public static void frameBegins(Frame frame, long number, IsoGameCharacter player) {
        if (stopped) return;
        try {
            LookBack.frameBegins(frame, number, player);
            Towed.frameBegins(player, LookBack.looking());
        } catch (Throwable problem) {
            stop("starting a frame", problem);
        }
    }

    public static FreeCam.Place centre(FreeCam.Place viewpointsOwn) {
        if (stopped) return viewpointsOwn;
        try {
            return LookBack.centre(viewpointsOwn);
        } catch (Throwable problem) {
            stop("centring the look-back view", problem);
            return viewpointsOwn;
        }
    }

    public static void hearing(boolean asks) {
        LookBack.hearing(asks);
    }

    public static float claim(CameraShot shot, float fieldOfItsHolder) {
        if (stopped) return fieldOfItsHolder;
        try {
            return LookBack.claim(shot, fieldOfItsHolder);
        } catch (Throwable problem) {
            stop("looking back", problem);
            return fieldOfItsHolder;
        }
    }

    public static void vehicleBegins(BaseVehicle vehicle) {
        if (!stopped) Towed.vehicleBegins(vehicle);
    }

    public static void modelPlaced(Matrix4f placed, Vector3f meshLow, Vector3f meshHigh) {
        if (stopped) return;
        try {
            Towed.model(placed, meshLow, meshHigh);
        } catch (Throwable problem) {
            stop("measuring what is towed", problem);
        }
    }

    public static void vehicleEnds() {
        if (!stopped) Towed.vehicleEnds();
    }

    // From here on: called on the render thread, as Viewpoint draws a frame.

    public static void betweenSteps(float share) {
        if (!stopped) Carry.betweenSteps(share);
    }

    public static void claimDrawn(Frame frame, float[] eye, float[] direction) {
        if (stopped) return;
        try {
            Carry.drawn(frame, eye, direction);
        } catch (Throwable problem) {
            stop("placing the look-back view", problem);
        }
    }

    public static void clearFrame(boolean on, boolean models, float[] eye, float chestX, float chestY, float chestZ) {
        if (stopped) return;
        try {
            SeeThrough.frame(on, models, eye, chestX, chestY, chestZ, System.nanoTime());
        } catch (Throwable problem) {
            stop("sizing the see-through", problem);
        }
    }

    public static void clearApplied(GlProgram program) {
        if (stopped) return;
        try {
            SeeThrough.apply(program);
        } catch (Throwable problem) {
            stop("widening the see-through", problem);
        }
    }

    static void say(String line) {
        System.out.println(TAG + line);
    }

    private static void stop(String during, Throwable problem) {
        stopped = true;
        say("switched off until the game restarts after a problem during " + during + ": " + problem);
        problem.printStackTrace(System.out);
    }

    private DrivingView() {}
}
