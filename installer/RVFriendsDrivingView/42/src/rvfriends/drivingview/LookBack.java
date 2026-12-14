package rvfriends.drivingview;

import java.util.concurrent.atomic.AtomicReferenceArray;

import org.joml.Vector3f;

import viewpoint.core.CameraShot;
import viewpoint.core.Frame;
import viewpoint.input.Camera;
import viewpoint.input.ClaimedCamera;
import viewpoint.input.FreeCam;
import viewpoint.input.Look;
import viewpoint.platform.AddonLive;
import viewpoint.platform.KeyBind;
import zombie.characters.IsoGameCharacter;
import zombie.vehicles.BaseVehicle;

/** The look-back view. Viewpoint is handed a camera of the kind it centres the world on, beside the vehicle and
 *  facing back, so it draws what that camera faces. The game's main thread runs this. */
final class LookBack {
    static final String DEFAULT_KEY = "BACKSLASH";
    static final float TURNED_OUTWARD = (float) Math.toRadians(10);
    static final float TILTED_DOWN = (float) Math.toRadians(4);
    static final float AHEAD_OF_EYE = 0.3f, ABOVE_EYE = 0.05f;
    static final float LOOKING_ASIDE = (float) Math.toRadians(20);
    static final int LEFT = 1, RIGHT = -1;
    private static final int FRAMES_KEPT = 4;
    private static final int FRAMES_LOOK_IS_HELD_AFTER = 2;

    private static final Glance glance = new Glance();
    private static final Vector3f ahead = new Vector3f();
    private static final float[] direction = new float[3];
    private static final CameraShot askedOfViewpoint = new CameraShot();
    private static final AtomicReferenceArray<Ride> rides = new AtomicReferenceArray<>(FRAMES_KEPT);

    private static KeyBind key;
    private static boolean centreHooked, claimHooked, saidUnavailable;

    private static BaseVehicle eyeIn;
    private static double eyeAhead, eyeLeft, eyeHeight;
    private static float lookAside, lookUp;
    private static int lookHeldFor;

    private static Frame filling;
    private static IsoGameCharacter player;
    private static boolean looking, switched, hearing;
    private static int side = LEFT;
    private static Ride.Place now, last, earlier;
    private static volatile FreeCam.Place centre;

    static void frameBegins(Frame filled, long number, IsoGameCharacter character) {
        if (key == null) key = declareKey();
        filling = filled;
        player = character;
        hearing = false;
        BaseVehicle vehicle = character == null ? null : character.getVehicle();
        boolean mayLook = vehicle != null && !character.isAiming();
        boolean wanted = mayLook && glance.update(AddonLive.down(key), System.nanoTime());
        if (!mayLook) glance.reset();
        boolean look = wanted && cameraIsFree() && vehicle == eyeIn;
        if (look && !looking) side = sideLookedAt(vehicle);
        if (look != looking) switchTo(look);
        now = look ? place(number, vehicle, side) : null;
        centre = look ? new FreeCam.Place(now.x, now.y, now.z, now.yaw, now.pitch) : null;
    }

    static boolean looking() {
        return looking;
    }

    /** Ours while looking back, unless another camera is on or it is the player's hearing that asks. */
    static FreeCam.Place centre(FreeCam.Place theirs) {
        centreHooked = true;
        FreeCam.Place ours = centre;
        return ours == null || theirs != null || hearing || FreeCam.active ? theirs : ours;
    }

    static void hearing(boolean asks) {
        hearing = asks;
    }

    /** Returns the frame's field of view in radians, or what Viewpoint had (not a number when nobody holds it). */
    static float claim(CameraShot shot, float fieldOfItsHolder) {
        claimHooked = true;
        Frame filled = filling;
        if (filled == null || shot != filled.cameraShot) return fieldOfItsHolder;
        IsoGameCharacter character = player;
        Ride.Place here = now;
        filling = null;
        player = null;
        if (here != null && (shot.claimed || FreeCam.active || !filled.onCamera)) {
            switchTo(false);
            glance.reset();
            now = here = null;
            centre = null;
        }
        if (switched) {
            switched = false;
            filled.scene.cameraCut = true;
        }
        BaseVehicle vehicle = character == null ? null : character.getVehicle();
        if (here == null) {
            ownView(filled, vehicle);
            return fieldOfItsHolder;
        }
        lookHeldFor = FRAMES_LOOK_IS_HELD_AFTER;
        holdLook(heading(vehicle));
        shot.claimed = true;
        shot.claimX = here.x;
        shot.claimY = here.y;
        shot.claimZ = here.z;
        shot.claimYaw = here.yaw;
        shot.claimPitch = here.pitch;
        shot.claimRoll = 0f;
        rides.set(slot(here.frame), Ride.between(here, last, earlier));
        earlier = last;
        last = here;
        return (float) Math.toRadians(Settings.LOOK_BACK_FIELD.get());
    }

    static Ride ride(long frameNumber) {
        Ride ride = rides.get(slot(frameNumber));
        return ride != null && ride.frame == frameNumber ? ride : null;
    }

    static Ride.Place place(long number, BaseVehicle vehicle, int side) {
        float heading = heading(vehicle);
        double aheadX = Math.cos(heading), aheadY = Math.sin(heading);
        double forward = eyeAhead + AHEAD_OF_EYE;
        double toTheLeft = side * (widestHalf(vehicle) + Settings.LOOK_BACK_OUT.get());
        float yaw = Look.wrap(heading + (float) Math.PI + side * TURNED_OUTWARD);
        Camera.direction(yaw, -TILTED_DOWN, direction);
        return new Ride.Place(number,
            vehicle.getX() + aheadX * forward + aheadY * toTheLeft,
            vehicle.getY() + aheadY * forward - aheadX * toTheLeft,
            vehicle.getZ() + eyeHeight + ABOVE_EYE / Ride.STOREY,
            yaw, -TILTED_DOWN, direction);
    }

    private static void switchTo(boolean look) {
        looking = look;
        switched = true;
        last = earlier = null;
        Trace.lookBack(look, side);
    }

    /** No free camera and no other add-on's camera is on, and Viewpoint asks us at both places a look back needs. */
    private static boolean cameraIsFree() {
        if (FreeCam.active) return false;
        ClaimedCamera.capture(askedOfViewpoint);
        if (askedOfViewpoint.claimed) return false;
        if (!centreHooked) FreeCam.centre();
        if (centreHooked && claimHooked) return true;
        if (!saidUnavailable) {
            saidUnavailable = true;
            DrivingView.say("the look-back view is not available: this Viewpoint does not ask add-ons for a camera "
                + "the way the one this was built for does.");
        }
        return false;
    }

    /** A frame from the player's own eye: where the eye is and which way they look are kept for the next look back.
     *  For two frames after one the look is put back instead, until what else turns it with the vehicle takes over. */
    private static void ownView(Frame filled, BaseVehicle vehicle) {
        boolean lookIsHeld = lookHeldFor > 0 && vehicle != null && vehicle == eyeIn;
        lookHeldFor = lookIsHeld ? lookHeldFor - 1 : 0;
        eyeIn = vehicle;
        if (vehicle == null) return;
        float heading = heading(vehicle);
        double east = (double) filled.camX - filled.eyeX - vehicle.getX();
        double south = (double) filled.camY - filled.eyeZ - vehicle.getY();
        eyeAhead = east * Math.cos(heading) + south * Math.sin(heading);
        eyeLeft = east * Math.sin(heading) - south * Math.cos(heading);
        eyeHeight = filled.camZ - vehicle.getZ() + filled.eyeY / Ride.STOREY;
        if (lookIsHeld) {
            holdLook(heading);
        } else {
            lookAside = Look.wrap(Look.yaw - heading);
            lookUp = Look.pitch;
        }
    }

    /** Turns the player's own look with the vehicle. Viewpoint asks about the camera after everything that turns
     *  the look as a frame starts, so this is the last word on it. */
    private static void holdLook(float heading) {
        Look.yaw = Look.wrap(heading + lookAside);
        Look.pitch = lookUp;
    }

    private static int sideLookedAt(BaseVehicle vehicle) {
        float turned = Look.wrap(Look.yaw - heading(vehicle));
        float aside = Math.abs(turned);
        if (aside > LOOKING_ASIDE && aside < Math.PI - LOOKING_ASIDE) return turned < 0f ? LEFT : RIGHT;
        return eyeLeft >= 0.0 ? LEFT : RIGHT;
    }

    private static float heading(BaseVehicle vehicle) {
        vehicle.getForwardVector(ahead);
        return (float) Math.atan2(ahead.z, ahead.x);
    }

    private static double widestHalf(BaseVehicle vehicle) {
        float widest = 0f;
        BaseVehicle next = vehicle;
        for (int i = 0; i <= Towed.LONGEST_TRAIN && next != null; i++, next = next.getVehicleTowing()) {
            if (next.getScript() != null) widest = Math.max(widest, next.getScript().getExtents().x);
        }
        return widest / 2.0;
    }

    private static KeyBind declareKey() {
        KeyBind declared = AddonLive.key("rvfdrive.lookBack", "Look back (tap or hold)", Settings.SECTION, DEFAULT_KEY,
            DrivingView::say);
        declared.describe("Shows the view back along the side of the vehicle you are in, from about where its door "
            + "mirror hangs. Tap it to switch the view on and tap again to switch it off, or hold it down for a "
            + "glance. You get the side you are looking out of, or the side you sit on when you look ahead. Your own "
            + "view stays as you left it while it is on, and aiming switches it off.");
        DrivingView.say(declared.bound() ? "the look-back key is " + declared.display() + "."
            : "the look-back key is not set: choose one in Viewpoint's settings window under RVFriends.");
        return declared;
    }

    private static int slot(long frameNumber) {
        return (int) (frameNumber & (FRAMES_KEPT - 1));
    }

    private LookBack() {}
}
