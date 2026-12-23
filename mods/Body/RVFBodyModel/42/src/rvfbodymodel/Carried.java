package rvfbodymodel;

import java.lang.reflect.Method;
import org.joml.Vector3f;
import zombie.characters.IsoGameCharacter;
import zombie.characters.IsoPlayer;
import zombie.vehicles.BaseVehicle;

/** Where somebody stands inside our driving coach. Its miles are not their own steps. Without the coach's mod nobody is carried. */
final class Carried {
    private static final long LOOK_AGAIN_NANOS = 5_000_000_000L;

    private static Method rideVehicle, rideX, rideZ;
    private static long lookedAt;
    private static boolean looked, off;

    private Carried() {
    }

    /** The coach that carries them, or null. Fills in their place aboard, in tiles along the coach and to its side, and the coach's heading. */
    static BaseVehicle by(IsoGameCharacter chr, double[] place) {
        if (!(chr instanceof IsoPlayer) || !found()) return null;
        try {
            if (!(rideVehicle.invoke(null, chr) instanceof BaseVehicle coach)) return null;
            double x = (Double) rideX.invoke(null, chr), z = (Double) rideZ.invoke(null, chr);
            Vector3f middle = coach.getWorldPos(0, 0, 0, new Vector3f()), side = coach.getWorldPos(1, 0, 0, new Vector3f()).sub(middle);
            Vector3f ahead = coach.getWorldPos(0, 0, 1, new Vector3f()).sub(middle);
            double heading = Math.atan2(ahead.y, ahead.x), c = Math.cos(heading), s = Math.sin(heading);
            double east = x * side.x + z * ahead.x, south = x * side.y + z * ahead.y;
            place[0] = c * east + s * south;
            place[1] = c * south - s * east;
            place[2] = heading;
            return coach;
        } catch (ReflectiveOperationException | RuntimeException e) {
            off = true;
            System.out.println("[RVFBodyModel] cloth takes the coach's travel for the wearer's own: " + e);
            return null;
        }
    }

    private static boolean found() {
        if (off || rideZ != null) return !off;
        long now = System.nanoTime();
        if (looked && now - lookedAt < LOOK_AGAIN_NANOS) return false;
        looked = true;
        lookedAt = now;
        try {
            Class<?> engine = Class.forName("trv.engine.Lua", false, Carried.class.getClassLoader());
            rideVehicle = engine.getMethod("rideVehicle", IsoPlayer.class);
            rideX = engine.getMethod("rideX", IsoPlayer.class);
            rideZ = engine.getMethod("rideZ", IsoPlayer.class);
        } catch (ClassNotFoundException e) {
            return false;
        } catch (NoSuchMethodException | LinkageError e) {
            off = true;
        }
        return !off;
    }
}
