package rvfriends.compat;

/** Ceiling Lights lists the levels from 0 up to a lamp's ceiling; below level -1 that fails and turns its sloped roofs off until the game restarts. */
public final class CeilingRoofs {
    private static volatile boolean said;

    public static boolean noneAbove(int ceilingLevel) {
        if (ceilingLevel >= 0) return false;
        if (ceilingLevel < -1 && !said) {
            said = true;
            System.out.println(CallSiteFixes.TAG + "Ceiling Lights looks for no roof below ground (ceiling on level " + ceilingLevel + ")");
        }
        return true;
    }
}
