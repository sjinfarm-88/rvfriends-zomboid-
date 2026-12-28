package rvfriends.roadphysics;

import java.lang.invoke.MethodHandles;
import java.lang.invoke.VarHandle;
import zombie.scripting.objects.VehicleScript;
import zombie.vehicles.BaseVehicle;

/** Forced by the game: its library reads the friction of a car's script at the moment the game sends the car's wheels,
 * so the script says 0 for just that moment. */
final class Slick {
    private static final VarHandle FRICTION = handle();
    private static VehicleScript changed;
    private static float before;

    static void begin(BaseVehicle vehicle) {
        end();
        VehicleScript script = vehicle.getScript();
        before = (float) FRICTION.get(script);
        changed = script;
        FRICTION.set(script, 0f);
        script.toBullet();
    }

    static void end() {
        if (changed == null) return;
        FRICTION.set(changed, before);
        changed.toBullet();
        changed = null;
    }

    private static VarHandle handle() {
        try {
            return MethodHandles.privateLookupIn(VehicleScript.class, MethodHandles.lookup())
                .findVarHandle(VehicleScript.class, "wheelFriction", float.class);
        } catch (ReflectiveOperationException gone) {
            throw new IllegalStateException("the game's vehicle scripts have no wheelFriction any more", gone);
        }
    }

    private Slick() {}
}
