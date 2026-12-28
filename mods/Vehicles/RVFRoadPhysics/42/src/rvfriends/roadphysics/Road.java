package rvfriends.roadphysics;

import java.util.ArrayList;
import java.util.Collections;
import java.util.IdentityHashMap;
import java.util.Iterator;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.WeakHashMap;
import org.joml.Vector3f;
import se.krka.kahlua.vm.KahluaTable;
import zombie.GameTime;
import zombie.characters.IsoGameCharacter;
import zombie.characters.IsoPlayer;
import zombie.iso.IsoWorld;
import zombie.network.GameClient;
import zombie.network.GameServer;
import zombie.network.PacketTypes;
import zombie.network.packets.INetworkPacket;
import zombie.vehicles.BaseVehicle;

public final class Road {
    static final String TAG = "[RVFRoadPhysics] ";
    static final float STEP = 0.01f;
    private static final float NEAR = 14f;

    static volatile boolean driving = true;
    static volatile boolean crashes = true;
    static float help = 0.7f;

    private static final Map<BaseVehicle, Rig> RIGS = new IdentityHashMap<>();
    private static final Map<BaseVehicle, Watch> WATCHED = new IdentityHashMap<>();
    private static final Set<BaseVehicle> LEFT_TO_THE_GAME = Collections.newSetFromMap(new WeakHashMap<>());
    private static final List<Rig> driven = new ArrayList<>();
    private static final Motion motion = new Motion();
    private static volatile boolean stopped;
    private static long frame;
    private static int steps;

    public static void frameBegins() {
        if (stopped || GameServer.server) return;
        try {
            Lua.keepKnown();
            Slick.end();
            frame++;
            steps = 0;
            Raising.frame();
            Wreck.frameBegins();
            Winch.frame(sinceLast());
            findDriven();
            if (driven.isEmpty()) return;
            Weather.look();
            for (Rig rig : driven) {
                if (rig.ours != (driving && rig.wanted())) change(rig);
                rig.hands.help = help;
                if (rig.ours) rig.look(sinceLast());
            }
            if (crashes) watch();
        } catch (Throwable problem) {
            stop("starting a frame", problem);
        }
    }

    public static void step() {
        if (stopped || driven.isEmpty() && !Raising.any() && !Wreck.any() && !Winch.any()) return;
        try {
            steps++;
            Raising.step(motion, STEP);
            Wreck.step(motion, STEP);
            Winch.step(motion, STEP);
            if (steps > 1) feelLastStep();
            for (Rig rig : driven) {
                if (!rig.ours || !rig.vehicle.isPhysicsActive() || !motion.read(rig.vehicle.vehicleId)) continue;
                if (!rig.step(motion, STEP)) leaveToTheGame(rig);
            }
        } catch (Throwable problem) {
            stop("moving a car", problem);
        }
    }

    /** Forced by the game: its library's word that a vehicle touched something holds for the steps of one frame, so a frame's blows are all felt before it ends. */
    private static void feelLastStep() {
        for (Watch watch : WATCHED.values()) {
            if (!watch.vehicle.isPhysicsActive() || !motion.read(watch.vehicle.vehicleId)) {
                watch.impact.forget();
                continue;
            }
            Rig rig = RIGS.get(watch.vehicle);
            watch.step(motion, rig != null && rig.ours ? rig : null, STEP);
        }
    }

    public static void frameEnds() {
        if (stopped || steps == 0) return;
        try {
            feelLastStep();
            Raising.finish();
            for (Rig rig : driven) if (rig.ours) rig.show();
            for (Watch watch : WATCHED.values()) {
                if (!watch.frame(WATCHED.values(), steps * STEP)) continue;
                if (watch.mayBeHeard()) Noise.of(watch);
                Lua.crashed(watch);
            }
        } catch (Throwable problem) {
            stop("ending a frame", problem);
        }
    }

    public static void wheelsBegin(BaseVehicle vehicle) {
        if (stopped || GameServer.server) return;
        Rig rig = RIGS.get(vehicle);
        if (rig == null || !rig.ours) return;
        try {
            Slick.begin(vehicle);
        } catch (Throwable problem) {
            stop("taking the grip of the game's tires away", problem);
        }
    }

    public static void wheelsEnd() {
        try {
            Slick.end();
        } catch (Throwable problem) {
            stop("giving the game's tires their grip back", problem);
        }
    }

    public static boolean reports(BaseVehicle vehicle) {
        return !stopped && crashes && !GameServer.server && WATCHED.containsKey(vehicle) && Lua.listens();
    }

    public static int pastGuard(BaseVehicle vehicle, IsoGameCharacter hit, int damage) {
        if (stopped || !crashes || damage <= 1) return damage;
        Vector3f ahead = vehicle.getForwardVector(new Vector3f());
        boolean front = (hit.getX() - vehicle.getX()) * ahead.x + (hit.getY() - vehicle.getY()) * ahead.z > 0f;
        Object share = Lua.ask(front ? "guardFront" : "guardRear", vehicle);
        return share instanceof Double through ? Math.max(1, (int) Math.round(damage * through)) : damage;
    }

    static boolean raise(BaseVehicle vehicle, IsoPlayer by) {
        try {
            return !stopped && Raising.begin(vehicle, by);
        } catch (Throwable problem) {
            stop("putting a car back on its wheels", problem);
            return false;
        }
    }

    static boolean winch(BaseVehicle truck, KahluaTable state) {
        try {
            return !stopped && Winch.set(truck, state);
        } catch (Throwable problem) {
            stop("laying out a winch rope", problem);
            return false;
        }
    }

    static boolean works() {
        return !stopped;
    }

    static Rig rig(BaseVehicle vehicle) {
        return RIGS.get(vehicle);
    }

    private static float sinceLast() {
        return Math.min(0.1f, GameTime.getInstance().getPhysicsSecondsSinceLastUpdate());
    }

    private static void findDriven() {
        driven.clear();
        for (int i = 0; i < IsoPlayer.numPlayers; i++) {
            IsoPlayer player = IsoPlayer.players[i];
            BaseVehicle vehicle = player == null || player.isDead() ? null : player.getVehicle();
            if (vehicle == null || vehicle.getDriver() != player || !Rig.canRide(vehicle) || LEFT_TO_THE_GAME.contains(vehicle)) continue;
            Rig rig = RIGS.computeIfAbsent(vehicle, Rig::new);
            rig.lastFrame = frame;
            rig.handsOn = true;
            if (rig.fits()) driven.add(rig);
        }
        for (Iterator<Rig> all = RIGS.values().iterator(); all.hasNext(); ) {
            Rig rig = all.next();
            if (rig.lastFrame == frame) continue;
            if (rig.slidesOn()) {
                rig.handsOn = false;
                driven.add(rig);
                continue;
            }
            all.remove();
            if (rig.ours && rig.vehicle.getController() != null) rig.leave();
        }
        if (driven.isEmpty()) WATCHED.clear();
    }

    private static void leaveToTheGame(Rig rig) {
        rig.leave();
        LEFT_TO_THE_GAME.add(rig.vehicle);
        say(rig.vehicle.getScriptName() + " drives as in the unmodded game until the next start: its tires came to no sensible force");
    }

    private static void change(Rig rig) {
        if (rig.ours) rig.leave();
        else rig.take();
    }

    private static void watch() {
        for (BaseVehicle vehicle : IsoWorld.instance.currentCell.getVehicles()) {
            if (vehicle.getController() == null || vehicle.getScript() == null || !ours(vehicle) || !isNear(vehicle) || Raising.has(vehicle)) continue;
            Watch watch = WATCHED.get(vehicle);
            if (watch == null) {
                WATCHED.put(vehicle, watch = new Watch(vehicle));
                Figures figures = Figures.of(vehicle);
                if (figures != null) Weight.set(vehicle, figures.kg);
            }
            watch.lastFrame = frame;
            if (Wreck.is(vehicle)) Wreck.loosen(vehicle);
        }
        WATCHED.values().removeIf(watch -> watch.lastFrame != frame && watch.crash.quiet());
    }

    static boolean ours(BaseVehicle vehicle) {
        return !GameClient.client || !vehicle.isNetPlayerAuthorization(BaseVehicle.Authorization.Remote)
            && !vehicle.isNetPlayerAuthorization(BaseVehicle.Authorization.RemoteCollide);
    }

    /** Forced by the game: its message for a bumped parked car hands it to the machine of the player who moves it. */
    static void takeOver(BaseVehicle vehicle, IsoPlayer by) {
        if (!GameClient.client || vehicle.isLocalPhysicSim() || vehicle.getDriver() != null) return;
        INetworkPacket.send(PacketTypes.PacketType.VehicleCollide, vehicle, by, true);
        vehicle.authorizationClientCollide(by);
    }

    private static boolean isNear(BaseVehicle vehicle) {
        for (Rig rig : driven) {
            if (rig.vehicle == vehicle || Math.hypot(vehicle.getX() - rig.vehicle.getX(), vehicle.getY() - rig.vehicle.getY()) < NEAR) return true;
        }
        return false;
    }

    static void stop(String during, Throwable problem) {
        if (stopped) return;
        stopped = true;
        say("switched off until the game restarts, because of a problem while " + during + ": " + problem);
        problem.printStackTrace();
        try {
            Slick.end();
            for (Rig rig : RIGS.values()) if (rig.ours) rig.leave();
        } catch (Throwable also) {
            say("and a car kept its slippery tires: " + also);
        }
        RIGS.clear();
        WATCHED.clear();
        driven.clear();
        Raising.forget();
        Wreck.forget();
        Winch.forget();
    }

    static void say(String line) {
        System.out.println(TAG + line);
    }

    private Road() {}
}
