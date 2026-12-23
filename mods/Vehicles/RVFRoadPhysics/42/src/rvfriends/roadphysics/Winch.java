package rvfriends.roadphysics;

import java.util.ArrayList;
import java.util.IdentityHashMap;
import java.util.List;
import java.util.Map;
import org.joml.Vector3f;
import se.krka.kahlua.vm.KahluaTable;
import zombie.characters.IsoGameCharacter;
import zombie.characters.IsoPlayer;
import zombie.core.physics.WorldSimulation;
import zombie.network.GameClient;
import zombie.scripting.objects.ModelAttachment;
import zombie.vehicles.BaseVehicle;

/** The winches in use nearby. Every player's machine draws the rope and pulls the vehicles that it moves itself. */
final class Winch {
    private static final float STOREY = 2.44949f;
    private static final float HAND = 0.95f;
    private static final float LOW_ON_THE_TREE = 0.5f;
    private static final float REACHES_OUT = 0.25f;
    private static final float CARRIED = 0.09f;
    private static final float IDLE = 0.03f;
    private static final float PROGRESS = 0.03f;
    private static final float ASK_AGAIN = 1f;
    private static final Map<BaseVehicle, Winch> OUT = new IdentityHashMap<>();
    private static final List<BaseVehicle> GONE = new ArrayList<>();

    final Cable cable;
    /** Whom it is run by when that is a player on this machine. */
    private IsoPlayer by;
    private IsoGameCharacter carrier;
    private BaseVehicle load;
    private final Vector3f loadSpot = new Vector3f();
    private final Vector3f anchor = new Vector3f();
    private boolean reels;
    boolean home;
    float still;
    float ampSeconds;

    private final BaseVehicle truck;
    private final Rope rope;
    private final Vector3f truckSpot;
    private final End front = new End();
    private final End far = new End();
    private final Vector3f from = new Vector3f();
    private final Vector3f to = new Vector3f();
    private float closest = Float.MAX_VALUE;
    private float untilAsk;

    private Winch(BaseVehicle truck, float kg) {
        this.truck = truck;
        cable = new Cable(kg);
        rope = new Rope(truck);
        truckSpot = spot(truck, "winch", true);
    }

    static Winch of(BaseVehicle truck) {
        return OUT.get(truck);
    }

    static void away(BaseVehicle truck) {
        Winch winch = OUT.remove(truck);
        if (winch != null) winch.rope.remove();
    }

    /** Tells where the rope goes now; a machine asks again when the truck has come into view. */
    static boolean set(BaseVehicle truck, KahluaTable now) {
        if (now == null || truck.getController() == null) {
            away(truck);
            return false;
        }
        BaseVehicle load = now.rawget("load") instanceof BaseVehicle vehicle ? vehicle : null;
        if (load != null && load.getController() == null) return false;
        Winch winch = OUT.computeIfAbsent(truck, t -> new Winch(t, Figures.number(now, "kg", 0f)));
        winch.carrier = now.rawget("carrier") instanceof IsoGameCharacter person ? person : null;
        winch.by = now.rawget("by") instanceof IsoPlayer player && player.isLocalPlayer() ? player : null;
        winch.tie(load, Boolean.TRUE.equals(now.rawget("front")));
        winch.anchor.set(Figures.number(now, "x", 0f) - WorldSimulation.instance.offsetX, Figures.number(now, "z", 0f) * STOREY + LOW_ON_THE_TREE, Figures.number(now, "y", 0f) - WorldSimulation.instance.offsetY);
        winch.reel(Boolean.TRUE.equals(now.rawget("reels")));
        return true;
    }

    static boolean any() {
        return !OUT.isEmpty();
    }

    /** Whether a driver should let this vehicle roll: it is the load, or its own winch pulls it to a tree. */
    static boolean moves(BaseVehicle vehicle) {
        for (Winch winch : OUT.values()) if (winch.reels && (winch.load == null ? winch.truck : winch.load) == vehicle) return true;
        return false;
    }

    static void frame(float dt) {
        for (Winch winch : OUT.values()) {
            if (winch.truck.getController() == null || winch.load != null && winch.load.getController() == null) GONE.add(winch.truck);
            else winch.look(dt);
        }
        for (BaseVehicle truck : GONE) away(truck);
        GONE.clear();
    }

    static void step(Motion motion, float dt) {
        for (Winch winch : OUT.values()) if (winch.reels && !winch.home) winch.pull(motion, dt);
    }

    static void forget() {
        OUT.clear();
    }

    /** Where a rope is tied to a vehicle: at one of its towing points, or in the middle of its nose or tail. */
    private static Vector3f spot(BaseVehicle vehicle, String attachment, boolean front) {
        ModelAttachment known = vehicle.getScript().getAttachmentById(attachment);
        if (known != null) return vehicle.getAttachmentLocalPos(attachment, new Vector3f());
        Vector3f middle = vehicle.getScript().getCenterOfMassOffset();
        float half = vehicle.getScript().getExtents().z / 2f;
        return new Vector3f(middle.x, middle.y, middle.z + (front ? half : -half));
    }

    private void tie(BaseVehicle to, boolean front) {
        load = to;
        if (to != null) loadSpot.set(spot(to, front ? "trailerfront" : "trailer", front));
    }

    private void reel(boolean on) {
        if (on && !reels) {
            closest = Float.MAX_VALUE;
            still = 0f;
            home = false;
        }
        reels = on;
    }

    private void look(float dt) {
        if (reels) {
            untilAsk -= dt;
            keepMoving(truck);
            if (load != null) keepMoving(load);
            if (untilAsk <= 0f) untilAsk = ASK_AGAIN;
            still += dt;
            if (cable.length > 0f && cable.length < closest - PROGRESS) {
                closest = cable.length;
                still = 0f;
            }
        }
        truck.jniTransform.transform(from.set(truckSpot));
        float floor = (float) Math.floor(truck.getZ() + 0.1f) * STOREY;
        if (carrier != null) hand(floor);
        else if (load != null) load.jniTransform.transform(to.set(loadSpot));
        else to.set(anchor);
        cable.length = (float) Math.hypot(from.x - to.x, from.z - to.z);
        rope.lay(from, to, load, reels && cable.tension > 0f ? 0f : carrier != null ? CARRIED : IDLE, floor, dt);
    }

    private void hand(float floor) {
        float x = (float) Math.cos(carrier.getDirectionAngleRadians());
        float y = (float) Math.sin(carrier.getDirectionAngleRadians());
        to.set(carrier.getX() - WorldSimulation.instance.offsetX + x * REACHES_OUT, floor + HAND, carrier.getY() - WorldSimulation.instance.offsetY + y * REACHES_OUT);
    }

    private void keepMoving(BaseVehicle vehicle) {
        if (Wreck.is(vehicle)) Wreck.loosen(vehicle);
        if (by != null && untilAsk <= 0f) Road.takeOver(vehicle, by);
        if (isOurs(vehicle)) vehicle.setPhysicsActive(true);
    }

    private static boolean isOurs(BaseVehicle vehicle) {
        return !GameClient.client || vehicle.isLocalPhysicSim();
    }

    private void pull(Motion motion, float dt) {
        boolean movesTruck = isOurs(truck);
        boolean movesLoad = load != null && isOurs(load);
        if (!movesTruck && !movesLoad && by == null || !tied(motion, truck, truckSpot, front)) return;
        if (load == null) far.fixed(anchor);
        else if (!tied(motion, load, loadSpot, far)) return;
        home = !cable.step(front, far, dt);
        if (home) return;
        if (movesTruck) front.pull(cable.pull, -1f);
        if (movesLoad) far.pull(cable.pull, 1f);
        ampSeconds += cable.amps() * Cable.QUICKER * dt;
    }

    private static boolean tied(Motion motion, BaseVehicle vehicle, Vector3f spot, End end) {
        return end.read(motion, vehicle.vehicleId, spot, vehicle.getScript().getCenterOfMassOffset(), vehicle.getFudgedMass());
    }
}
