package rvfriends.tbfix;

/** ZombieBuddy runs main() when the mod loads; the patches in this package are applied right after. */
public class Main {
    public static final String VERSION = "1.0.1";

    public static void main(String[] args) {
        System.out.println(Guard.TAG + VERSION + " loaded: guards vtb.aiming.AdsSightBridge.ray (sight within "
            + Guard.SIGHT_REACH + " m of the eye) and vtb.collision.ProjectileCollision.gather (world levels only, "
            + (int) Guard.MAX_SEGMENT_M + " m at most).");
    }
}
