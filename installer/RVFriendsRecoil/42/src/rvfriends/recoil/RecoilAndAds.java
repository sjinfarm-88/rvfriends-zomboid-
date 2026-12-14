package rvfriends.recoil;

import java.lang.reflect.Method;

import viewpoint.platform.AddonLive;
import viewpoint.platform.LiveSettings;

/** Recoil & ADS, never patched: the sight call it has for other mods, and its Recoil amount in Viewpoint's settings. */
final class RecoilAndAds {
    private static final String OWN_RECOIL_AMOUNT = "pvads.recoilAmount";
    private static final double[] sightLine = new double[7];
    private static Method sightRay, findSetting;

    static synchronized boolean isThere() throws ReflectiveOperationException {
        if (sightRay == null) {
            Class<?> sight = find("pvads.Sight");
            if (sight != null) sightRay = sight.getMethod("ray", double[].class);
        }
        return sightRay != null;
    }

    static synchronized boolean sightsAreUp() throws ReflectiveOperationException {
        return isThere() && (boolean) sightRay.invoke(null, (Object) sightLine);
    }

    static boolean ownRecoilIsOff() throws ReflectiveOperationException {
        LiveSettings.Number amount = ownRecoilAmount();
        return amount != null && amount.get() == 0f;
    }

    static void keepOwnRecoilOff() throws ReflectiveOperationException {
        LiveSettings.Number amount = ownRecoilAmount();
        if (amount == null || amount.get() == 0f) return;
        float was = amount.get();
        amount.set(0f);
        if (amount.get() == was) return;
        AddonLive.edited();
        SteadyRecoil.say("Recoil & ADS's own Recoil amount was " + was + " and is now " + amount.get() + ": its recoil shakes "
            + "out of control when the game runs slowly, and this add-on supplies the recoil instead. To have it back, turn off "
            + "\"Steady recoil with the sights up\" in Viewpoint's settings under RVFriends and raise its Recoil amount again.");
    }

    /** Null until Recoil & ADS has put its Recoil amount into Viewpoint's settings. */
    private static synchronized LiveSettings.Number ownRecoilAmount() throws ReflectiveOperationException {
        if (findSetting == null) {
            Method find = LiveSettings.class.getDeclaredMethod("find", String.class);
            find.setAccessible(true);
            findSetting = find;
        }
        return findSetting.invoke(null, OWN_RECOIL_AMOUNT) instanceof LiveSettings.Number amount ? amount : null;
    }

    private static Class<?> find(String name) {
        ClassLoader[] loaders = {RecoilAndAds.class.getClassLoader(), Thread.currentThread().getContextClassLoader()};
        for (ClassLoader loader : loaders) {
            try {
                return Class.forName(name, true, loader);
            } catch (ClassNotFoundException | LinkageError notInThisLoader) {
                continue;
            }
        }
        return null;
    }

    private RecoilAndAds() {}
}
