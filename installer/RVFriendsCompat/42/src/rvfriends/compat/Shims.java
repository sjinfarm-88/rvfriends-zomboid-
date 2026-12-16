package rvfriends.compat;

import java.util.ArrayList;
import java.util.List;

import zombie.network.anticheats.Result;

public final class Shims {
    private static boolean widenFailed;

    public static <T> ArrayList<T> asArrayList(List<T> list) {
        if (list == null || list instanceof ArrayList<T>) return (ArrayList<T>) list;
        return new ArrayList<>(list);
    }

    /** Runs True Ballistics' long-shot rule, written for the 42.22 String result, on the 42.23 Result. */
    public static Result widenLongDistance(Result result, Object packet) {
        if (result == null || result.isAccepted() || widenFailed) return result;
        try {
            return vtb.Hooks.widenLongDistance(packet, result.description()) == null ? Result.ACCEPT : result;
        } catch (Throwable t) {
            widenFailed = true;
            System.out.println(CallSiteFixes.TAG + "True Ballistics' long-shot rule is unavailable, the game's check stays: " + t);
            return result;
        }
    }

    private Shims() {}
}
