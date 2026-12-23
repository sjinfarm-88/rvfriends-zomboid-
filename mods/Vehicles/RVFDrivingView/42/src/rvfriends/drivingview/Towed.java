package rvfriends.drivingview;

import org.joml.Matrix4f;
import org.joml.Vector3f;

import viewpoint.core.View;
import zombie.characters.IsoGameCharacter;
import zombie.vehicles.BaseVehicle;

/** Finds, on the game's main thread, where Viewpoint draws what the player's vehicle tows. */
final class Towed {
    static final int LONGEST_TRAIN = 3;
    static final Box[] NOTHING = new Box[0];

    private static final BaseVehicle[] train = new BaseVehicle[LONGEST_TRAIN];
    private static final Box.Builder[] builders = new Box.Builder[LONGEST_TRAIN];
    private static int towed, collecting = -1;
    private static boolean paused;
    private static volatile Box[] drawn = NOTHING;

    static {
        for (int i = 0; i < LONGEST_TRAIN; i++) builders[i] = new Box.Builder();
    }

    /** Hands the renderer what the frame before this one collected, then looks at what is towed now. A look back
     *  leaves both as they are, so the see-through is as it was when the view returns. */
    static void frameBegins(IsoGameCharacter player, boolean lookingBack) {
        collecting = -1;
        LeftOut.drawing(LeftOut.NOT_TOWED);
        paused = lookingBack;
        if (paused) return;
        hand();
        towed = 0;
        BaseVehicle own = player == null ? null : player.getVehicle();
        if (own == null || !Settings.SEE_THROUGH.get() || !View.thirdPerson) return;
        for (BaseVehicle next = own.getVehicleTowing(); next != null && next != own && towed < LONGEST_TRAIN;
                next = next.getVehicleTowing()) {
            builders[towed].clear(next.getId());
            train[towed++] = next;
        }
    }

    static void vehicleBegins(BaseVehicle vehicle) {
        collecting = -1;
        if (!paused) for (int i = 0; i < towed; i++) if (train[i] == vehicle) collecting = i;
        LeftOut.drawing(collecting >= 0 ? vehicle.getId() : LeftOut.NOT_TOWED);
    }

    static void model(Matrix4f placed, Vector3f meshLow, Vector3f meshHigh) {
        if (collecting >= 0) builders[collecting].add(placed, meshLow, meshHigh);
    }

    static void vehicleEnds() {
        collecting = -1;
        LeftOut.drawing(LeftOut.NOT_TOWED);
    }

    static Box[] drawn() {
        return drawn;
    }

    private static void hand() {
        Box[] before = drawn;
        if (towed == 0 && before.length == 0) return;
        Box[] found = new Box[towed];
        int count = 0;
        for (int i = 0; i < towed; i++) {
            Box box = builders[i].build();
            if (box != null) found[count++] = box;
            train[i] = null;
        }
        drawn = count == 0 ? NOTHING : count == found.length ? found : java.util.Arrays.copyOf(found, count);
        Trace.towed(before, drawn);
    }

    private Towed() {}
}
