package rvfriends.roadphysics;

import org.joml.Vector3f;
import se.krka.kahlua.vm.KahluaTable;
import zombie.characters.IsoGameCharacter;
import zombie.core.physics.Bullet;
import zombie.core.physics.CarController;
import zombie.inventory.InventoryItem;
import zombie.iso.IsoGridSquare;
import zombie.network.GameClient;
import zombie.network.ServerOptions;
import zombie.scripting.objects.CharacterTrait;
import zombie.scripting.objects.VehicleScript;
import zombie.vehicles.BaseVehicle;
import zombie.vehicles.TransmissionNumber;
import zombie.vehicles.VehiclePart;

/** A car that a player on this machine drives: their keys, its engine, and our tires under it instead of the library's. */
final class Rig {
    /** The game stops every vehicle at 34 m/s, so that the map can load ahead. */
    private static final float TOP = 34f * 3.6f;
    private static final float ROLLS = 5f;
    private static final float LOOK_AGAIN = 1f;
    /** Four good brakes of the lightest kind, in the game's unit. */
    private static final float GOOD_BRAKES = 80f;
    private static final float LEVER_IS_STRONGER = 13f;
    private static final float SPRING_BRAKES = 20f;
    /** The library pushes with every one of the two driven wheels, so the game's figure counts twice. */
    private static final float GAME_PUSHES = 2f;
    private static final float GAME_COASTS = 0.035f;
    private static final float HEAVY = 4500f;
    /** Below this a car without gas is held, so that it doesn't creep away, m/s. */
    private static final float HOLDS_BELOW = 1.2f;
    private static final float DRIES = 0.2f;
    private static final float SLIPS_UP = 0.6f;

    final BaseVehicle vehicle;
    final CarSpec car = new CarSpec();
    final Drive drive = new Drive(car);
    final Hands hands = new Hands();
    /** Null in a car without real figures: its push then comes from the game's own engine. */
    Power power;
    boolean ours;
    long lastFrame;

    private CarSpec asBuilt;
    private final int[] wheel = new int[4];
    private final float[] spring = new float[4];
    private final Vector3f at = new Vector3f();
    private Figures figures;
    private boolean fitted;
    private float untilLook;
    private float turnKey;
    private float gasKey;
    private float brakeKey;
    private float borrowed;
    private boolean backward;
    private float loose;
    private float crawls = TOP;
    private float slips;

    Rig(BaseVehicle vehicle) {
        this.vehicle = vehicle;
        findWheels();
    }

    static boolean canRide(BaseVehicle vehicle) {
        return vehicle.getScript() != null && vehicle.getScript().getWheelCount() == 4 && vehicle.getController() != null
            && !vehicle.isBurntOrSmashed();
    }

    /** Whether the car should ride on our tires now. A parked or stalled car stays with the game, which holds it still. */
    boolean wanted() {
        if (vehicle.getVehicleTowedBy() != null || vehicle.isBurntOrSmashed()) return false;
        if (GameClient.client && !vehicle.isLocalPhysicSim()) return false;
        return vehicle.isEngineRunning() || Math.abs(vehicle.getCurrentSpeedKmHour()) > ROLLS;
    }

    void take() {
        ours = true;
        untilLook = 0f;
        drive.forget();
        hands.steer = vehicle.getController().getVehicleSteering();
        vehicle.updateBulletStats();
    }

    void leave() {
        ours = false;
        vehicle.updateBulletStats();
    }

    void look(float dt) {
        untilLook -= dt;
        if (untilLook <= 0f) {
            untilLook = LOOK_AGAIN;
            inspect();
        }
        pedals();
        floor(dt);
        shiftFourByFour(dt);
        if (!vehicle.isPhysicsActive()) drive.forget();
    }

    void step(Motion now, float dt) {
        for (int i = 0; i < 4; i++) spring[i] = now.spring[wheel[i]];
        hands.step(drive, turnKey, gasKey, brakeKey, dt);
        drive.push = push(dt);
        drive.step(now.turn, now.vx, now.vUp, now.vy, spring, dt);
        if (!drive.force.isFinite() || !drive.torque.isFinite()) throw new IllegalStateException("no sensible force for " + vehicle.getScriptName());
        Bullet.controlVehicle(vehicle.vehicleId, 1e-4f, 0f, drive.steer);
        Bullet.applyCentralForceToVehicle(vehicle.vehicleId, drive.force.x, drive.force.y, drive.force.z);
        Bullet.applyTorqueToVehicle(vehicle.vehicleId, drive.torque.x, drive.torque.y, drive.torque.z);
    }

    /** What the game shows and plays: engine speed, gear and the squeal of the tires. */
    void show() {
        if (power != null && vehicle.isEngineRunning()) {
            vehicle.setEngineSpeed(power.rpm + SLIPS_UP * slips * hands.gas * Math.max(0f, power.redline - power.rpm));
            vehicle.transmissionNumber = TransmissionNumber.fromIndex(power.gear);
        }
        for (int i = 0; i < 4; i++) {
            float past = drive.ground[i] == Ground.ASPHALT && drive.load[i] > 0f ? Math.min(1f, Math.max(0f, drive.tires[i].used - 1f) * 2f) : 0f;
            vehicle.wheelInfo[wheel[i]].skidInfo = 1f - past * (1f - 0.7f * drive.snow[i]);
        }
    }

    private float push(float dt) {
        boolean runs = vehicle.isEngineRunning();
        if (power != null) return power.step(drive.vFront, runs ? hands.gas : 0f, backward, dt) * (runs ? 1f : 0f);
        if (!runs) return 0f;
        float drag = GAME_COASTS * car.mass * CarSpec.GRAVITY * Math.max(-1f, Math.min(1f, drive.vFront / 3f));
        return borrowed * hands.gas - drag * (1f - hands.gas);
    }

    private void pedals() {
        CarController c = vehicle.getController();
        CarController.ClientControls keys = c.clientControls;
        turnKey = Math.max(-1f, Math.min(1f, -keys.steering));
        boolean lever = keys.brake && c.isBreak();
        boolean onlyLever = lever && !keys.backward && !keys.forward;
        backward = c.isGasR();
        gasKey = c.isGas() ? cruise() : backward ? 1f : 0f;
        if (gasKey > 0f) gasKey *= Math.min(1f, Math.max(0f, (top() - Math.abs(vehicle.getCurrentSpeedKmHour())) / 6f));

        // other mods weaken the pedal or lock the wheels through the game's own brake figure
        float full = Math.max(1f, vehicle.getBrakingForce());
        float works = c.isBreak() ? Math.min(1f, c.brakingForce / full / (lever ? LEVER_IS_STRONGER : 1f)) : 0f;
        brakeKey = onlyLever ? 0f : works;
        if (!c.isBreak() && c.brakingForce > SPRING_BRAKES) brakeKey = Math.min(1f, c.brakingForce / full);
        if (gasKey == 0f && brakeKey == 0f && Math.abs(drive.vFront) < HOLDS_BELOW && !Winch.pulls(vehicle)) brakeKey = 0.35f;
        drive.handbrake = lever ? 1f : 0f;

        float most = GAME_PUSHES * vehicle.getEnginePower();
        borrowed = Math.max(-most, Math.min(most, GAME_PUSHES * c.engineForce));
    }

    /** Full gas, or with cruise control just as much as keeps the speed. */
    private float cruise() {
        CarController.ClientControls keys = vehicle.getController().clientControls;
        if (keys.forward && !keys.shift || !vehicle.isRegulator()) return slowHands() ? 0.75f : 1f;
        float missing = vehicle.getRegulatorSpeed() - vehicle.getCurrentSpeedKmHour();
        return Math.min(1f, Math.max(0f, 0.25f + missing * 0.15f));
    }

    private boolean slowHands() {
        IsoGameCharacter driver = vehicle.getDriver();
        return driver != null && driver.hasTrait(CharacterTrait.SUNDAY_DRIVER);
    }

    private float top() {
        float top = power == null ? TOP : figures.top > 0f ? figures.top : TOP;
        if (backward) top = 40f;
        if (slowHands()) top *= 0.75f;
        top = Math.min(top, crawls);
        return GameClient.client ? (float) Math.min(top, ServerOptions.instance.speedLimit.getValue()) : top;
    }

    private void floor(float dt) {
        float ease = Math.min(1f, dt / DRIES);
        VehicleScript script = vehicle.getScript();
        for (int i = 0; i < 4; i++) {
            Vector3f offset = script.getWheel(wheel[i]).getOffset();
            vehicle.getWorldPos(offset.x, offset.y, offset.z, at);
            IsoGridSquare under = Weather.square(at.x, at.y, vehicle.getZ());
            boolean open = under == null || under.isOutside();
            drive.ground[i] = Weather.ground(under);
            drive.rain[i] += ((open ? Weather.rain : 0f) - drive.rain[i]) * ease;
            drive.snow[i] += ((Weather.snow(under) ? 1f : 0f) - drive.snow[i]) * ease;
            drive.ice[i] += ((open && drive.ground[i] == Ground.ASPHALT ? Weather.ice : 0f) - drive.ice[i]) * ease;
        }
    }

    /** Nobody in the game can pull the lever, so a part-time four-wheel drive goes in where a driver would want it. */
    private void shiftFourByFour(float dt) {
        if (figures != null && !figures.drives.equals("part4") || figures == null && !asBuilt.drivesFront) return;
        boolean slippery = false;
        for (int i = 0; i < 4; i++) slippery |= drive.ground[i] != Ground.ASPHALT || drive.snow[i] > 0.3f || drive.ice[i] > 0.2f;
        loose = slippery ? 3f : Math.max(0f, loose - dt);
        car.drivesFront = loose > 0f;
    }

    private void findWheels() {
        VehicleScript script = vehicle.getScript();
        Vector3f model = script.getModelOffset();
        for (int i = 0; i < 4; i++) {
            int place = 0;
            Vector3f mine = script.getWheel(i).getOffset();
            for (int j = 0; j < 4; j++) if (j != i && inFront(script.getWheel(j).getOffset().z, j, mine.z, i)) place++;
            boolean front = place < 2;
            wheel[(front ? 0 : 2) + (mine.x + model.x > 0f ? 0 : 1)] = i;
        }
        for (int i = 0; i < 4; i++) {
            Vector3f offset = script.getWheel(wheel[i]).getOffset();
            car.x[i] = offset.x + model.x;
            car.z[i] = offset.z + model.z;
        }
        fitted = car.base() > 0.5f && car.track() > 0.3f;
    }

    private static boolean inFront(float z, int index, float thanZ, int thanIndex) {
        return z > thanZ || z == thanZ && index < thanIndex;
    }

    /** A vehicle whose wheels don't stand like a car's stays with the game. */
    boolean fits() {
        return fitted;
    }

    private void inspect() {
        Figures now = Figures.of(vehicle);
        if (now != figures || asBuilt == null) {
            figures = now;
            build();
        }
        if (figures != null) Weight.set(vehicle, figures.kg);
        load();
        tires();
        strength();
        wear();
    }

    private void wear() {
        KahluaTable worn = Lua.ask("wear", vehicle) instanceof KahluaTable t ? t : null;
        crawls = worn == null ? TOP : Figures.number(worn, "crawls", TOP);
        slips = worn == null ? 0f : Figures.number(worn, "slip", 0f);
    }

    private void build() {
        VehicleScript script = vehicle.getScript();
        float scale = figures != null && figures.wheelbase > 0f ? car.base() / figures.wheelbase : 0.84f;
        Vector3f size = script.getExtents();
        Vector3f middle = script.getCenterOfMassOffset();
        float road = script.getModelOffset().y + script.getWheel(0).getOffset().y - script.getWheel(0).radius;
        float roof = middle.y + size.y / 2f - road;

        asBuilt = new CarSpec();
        asBuilt.mass = figures != null && figures.kg > 0f ? figures.kg : vehicle.getInitialMass();
        asBuilt.frontShare = figures != null ? figures.front : 0.55f;
        asBuilt.height = figures != null && figures.height > 0f ? figures.height * scale : Math.min(0.39f * roof, 0.48f * car.track());
        if (asBuilt.mass > HEAVY) {
            asBuilt.heavy();
            car.heavy();
        }
        String drives = figures != null ? figures.drives : script.getOffroadEfficiency() > 1.3f ? "part4" : "rear";
        asBuilt.drivesFront = !drives.equals("rear");
        car.drivesFront = drives.equals("front") || drives.equals("all4");
        car.drivesRear = !drives.equals("front");
        car.antilock = figures != null && figures.antilock;
        car.dragArea = figures != null && figures.drag > 0f ? figures.drag : 0.42f * size.x * roof / (0.84f * 0.84f);
        car.springRest = script.getSuspensionRestLength();
        car.springStiffness = script.getSuspensionStiffness();
        car.springIn = script.getSuspensionCompression();
        car.springOut = script.getSuspensionDamping();

        Figures.Engine engine = figures == null ? null : figures.engine;
        power = engine == null ? null : fit(engine);
    }

    private Power fit(Figures.Engine engine) {
        Power p = new Power();
        p.torqueRpm = engine.rpm;
        p.torque = engine.nm;
        p.idle = engine.idle;
        p.redline = engine.redline;
        p.bestRpm = engine.best;
        p.ratios = engine.ratios;
        p.reverse = engine.reverse;
        p.last = engine.axle;
        p.wheelRadius = engine.tire;
        p.automatic = engine.automatic;
        p.frontDrive = figures.drives.equals("front");
        p.rpm = Math.max(engine.idle, (float) vehicle.getEngineSpeed());
        return p;
    }

    /** What the car carries sits towards the back and lifts the weight a little. */
    private void load() {
        float mass = vehicle.getFudgedMass();
        float cargo = Math.max(0f, mass - asBuilt.mass);
        float share = cargo / mass;
        car.mass = mass;
        car.frontShare = Math.min(0.7f, Math.max(0.3f, asBuilt.frontShare * (1f - share) + 0.12f * share));
        car.height = asBuilt.height * (1f + 0.35f * share);
        Vector3f box = vehicle.getScript().getExtents();
        car.libraryYaw = mass / 12f * (box.x * box.x + box.z * box.z);
        car.realYaw = mass * 0.24f * car.base() * car.base();
        if (power != null) power.carMass = mass;
    }

    private void tires() {
        for (int i = 0; i < 4; i++) {
            VehiclePart tire = vehicle.getPartById("Tire" + vehicle.getScript().getWheel(wheel[i]).getId());
            InventoryItem item = tire == null ? null : tire.getInventoryItem();
            drive.drag[i] = 0f;
            if (tire == null) {
                drive.tread[i] = 1f;
                drive.wear[i] = 0.3f;
            } else if (item == null) {
                drive.tread[i] = 0.35f;
                drive.wear[i] = 0f;
                drive.drag[i] = 0.25f;
            } else {
                float air = Math.min(1f, tire.getContainerContentAmount() / Math.max(1f, tire.getContainerCapacity() - 10f));
                float flat = Math.min(1f, Math.max(0f, (0.7f - air) / 0.5f));
                drive.tread[i] = Math.min(1.1f, Math.max(0.9f, 0.7f + 0.2f * item.getWheelFriction())) * (1f - 0.45f * flat);
                drive.wear[i] = 1f - Math.min(1f, Math.max(0f, item.getCondition() / (float) Math.max(1, item.getConditionMax())));
                drive.drag[i] = 0.08f * flat;
            }
        }
        float brakes = hasBrakes() ? Math.min(1.15f, vehicle.getBrakingForce() / GOOD_BRAKES) : 1f;
        car.brakeMost = asBuilt.brakeMost * brakes * (figures != null ? figures.brakes : 1f);
        car.tireGrip = asBuilt.tireGrip * (figures != null ? figures.grip : 1f);
    }

    private boolean hasBrakes() {
        for (int i = 0; i < 4; i++) {
            if (vehicle.getPartById("Brake" + vehicle.getScript().getWheel(i).getId()) != null) return true;
        }
        return false;
    }

    /** The game weakens a poor engine, and a mod may have worked on it, so its own power figure decides how much of the real one is left. */
    private void strength() {
        if (power == null) return;
        float asNew = figures.engine.gamePower > 0f ? figures.engine.gamePower : vehicle.getScript().getEngineForce();
        power.strength = asNew > 0f ? Math.min(2f, Math.max(0.2f, vehicle.getEnginePower() / asNew)) : 1f;
    }
}
