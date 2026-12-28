package rvfriends.drivingview;

import org.joml.Matrix4f;
import org.joml.Vector3f;

import viewpoint.core.CameraShot;
import viewpoint.core.Frame;
import viewpoint.input.FreeCam;
import viewpoint.platform.GlProgram;
import viewpoint.render.FrameContext;
import zombie.characters.IsoGameCharacter;
import zombie.vehicles.BaseVehicle;

/** Forced by Viewpoint and the game: what a patch throws switches Viewpoint off for the session, or breaks off the
 *  game's own update of the player. */
public final class DrivingView {
    private static final String TAG = "[RVFDrivingView] ";
    private static volatile boolean stopped;

    static void loaded(String version) {
        try {
            say(version + " loaded: see through what you tow is " + (Settings.SEE_THROUGH.get() ? "on" : "off")
                + ", width " + Settings.SEE_THROUGH_WIDTH.get() + ", hidden while the camera is inside it: "
                + (Settings.HIDE_AROUND_CAMERA.get() ? "yes" : "no") + "; the look-back key is set up when a game starts.");
        } catch (Throwable problem) {
            stop("loading", problem);
        }
    }

    // Forced by Viewpoint: from here on it calls on the game's main thread, as it fills a frame.

    private static String viewpointHeightIn;

    public static float seatHeight(String vehicle, float viewpointsOwn) {
        if (stopped) return viewpointsOwn;
        try {
            float ours = SeatHeight.raise(vehicle, System.nanoTime());
            if (viewpointsOwn == 0f) return ours;
            if (!vehicle.equals(viewpointHeightIn)) {
                viewpointHeightIn = vehicle;
                say(vehicle + " has Viewpoint's own seated eye height, so this add-on's seat height is left out there");
            }
            return viewpointsOwn;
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
            Draws.frameBegins(frame.scene.models, Towed.leftOutNow());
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
        if (stopped) return;
        try {
            LookBack.hearing(asks);
        } catch (Throwable problem) {
            stop("marking that the hearing asks", problem);
        }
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
        if (stopped) return;
        try {
            Towed.vehicleBegins(vehicle);
            Draws.of(vehicle);
        } catch (Throwable problem) {
            stop("marking which vehicle is placed", problem);
        }
    }

    public static void modelPlaced(Matrix4f placed, Vector3f meshLow, Vector3f meshHigh) {
        if (stopped) return;
        try {
            Towed.model(placed, meshLow, meshHigh);
        } catch (Throwable problem) {
            stop("measuring what is towed", problem);
        }
    }

    public static int drawAdded(Object draws, Matrix4f placed, int flags) {
        if (stopped) return flags;
        try {
            return Draws.flags(draws, placed, flags);
        } catch (Throwable problem) {
            stop("leaving what is towed out of the picture", problem);
            return flags;
        }
    }

    public static void vehicleEnds() {
        if (stopped) return;
        try {
            Towed.vehicleEnds();
            Draws.ofNobody();
        } catch (Throwable problem) {
            stop("marking which vehicle is placed", problem);
        }
    }

    public static void personBegins(IsoGameCharacter person) {
        if (stopped) return;
        try {
            Draws.of(person);
        } catch (Throwable problem) {
            stop("marking which person is placed", problem);
        }
    }

    public static void personEnds() {
        if (stopped) return;
        try {
            Draws.ofNobody();
        } catch (Throwable problem) {
            stop("marking which person is placed", problem);
        }
    }

    // Forced by Viewpoint: from here on it calls on the render thread, as it draws a frame.

    public static void betweenSteps(float share) {
        if (stopped) return;
        try {
            Carry.betweenSteps(share);
        } catch (Throwable problem) {
            stop("noting where between two game steps the frame is drawn", problem);
        }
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

    private static boolean glassStopped;

    /** Forced by the graphics card: what it refuses to draw shows only as it is drawn. Without its glass, what you tow
     *  is still left out of the picture. */
    public static void pictureDone(FrameContext frame) {
        if (stopped || glassStopped) return;
        try {
            Glass.draw(frame);
        } catch (Throwable problem) {
            glassStopped = true;
            say("no glass in place of what you tow until the game restarts, after a problem drawing it: " + problem);
            problem.printStackTrace(System.out);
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
