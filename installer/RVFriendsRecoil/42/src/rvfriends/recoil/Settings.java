package rvfriends.recoil;

import viewpoint.platform.AddonLive;
import viewpoint.platform.LiveSettings;

final class Settings {
    private static final String SECTION = "RVFriends/Steady recoil";

    static final LiveSettings.Toggle ON =
        AddonLive.toggle("rvfrecoil.on", "Steady recoil", SECTION, true);
    static final LiveSettings.Toggle FROM_THE_HIP =
        AddonLive.toggle("rvfrecoil.fromTheHip", "Also when aiming from the hip", SECTION, true);
    static final LiveSettings.Number AMOUNT =
        AddonLive.number("rvfrecoil.amount", "Recoil amount", SECTION, 0f, 3f, 0.05f, 1f);
    static final LiveSettings.Number RAPID_FIRE =
        AddonLive.number("rvfrecoil.rapidFire", "Automatic and burst fire", SECTION, 0f, 1f, 0.05f, 0.4f);
    static final LiveSettings.Number SHARE_RETURNED =
        AddonLive.number("rvfrecoil.shareReturned", "How much of the kick comes back", SECTION, 0f, 1f, 0.05f, 0.7f);
    static final LiveSettings.Toggle LOG =
        AddonLive.toggle("rvfrecoil.log", "Write every shot to the log", SECTION, false);

    static {
        ON.describe("Each shot throws the aim up and a little sideways, and most of it comes back. It stays steady "
            + "however slowly the game runs. While this is on, Recoil & ADS's own Recoil amount is kept at 0, because "
            + "that recoil shakes out of control at low speeds. To use Recoil & ADS's recoil again, turn this off and "
            + "raise its Recoil amount.");
        FROM_THE_HIP.describe("Off: only with the sights up. From the hip, Viewpoint's own Camera recoil and Weapon "
            + "recoil play as well, and their sliders are under Camera, Impact.");
        AMOUNT.describe("1 is the normal kick, 0 is none. Bigger guns kick harder; Aiming and Strength soften it.");
        RAPID_FIRE.describe("Each shot in automatic or burst fire kicks this share of a single shot from the same gun. "
            + "0.4 is the normal kick, 1 kicks as hard as single shots.");
        SHARE_RETURNED.describe("1 brings the aim all the way back after each shot, 0 leaves it where the kick put it.");
        LOG.describe("For finding problems: one line in console.txt for each of your shots.");
        FROM_THE_HIP.enabledWhen(ON::get);
        AMOUNT.enabledWhen(ON::get);
        RAPID_FIRE.enabledWhen(ON::get);
        SHARE_RETURNED.enabledWhen(ON::get);
        LOG.enabledWhen(ON::get);
    }

    private Settings() {}
}
