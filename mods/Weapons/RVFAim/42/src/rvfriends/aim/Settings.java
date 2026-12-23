package rvfriends.aim;

import viewpoint.platform.AddonLive;
import viewpoint.platform.LiveSettings;

final class Settings {
    private static final String SECTION = "RVF/Aiming and recoil";

    static final LiveSettings.Toggle ON = AddonLive.toggle("rvfaim.on", "Aim down the sights", SECTION, true);
    static final LiveSettings.Choice FEEL = AddonLive.choice("rvfaim.feel", "Recoil feel", SECTION,
        new String[] {"Planted", "Earned", "Raw"}, Feel.EARNED.ordinal());
    static final LiveSettings.Choice HANDLING = AddonLive.choice("rvfaim.handling", "Gun weight in the hands", SECTION,
        new String[] {"Light", "Balanced", "Heavy"}, Handling.BALANCED.ordinal());
    static final LiveSettings.Number ZOOM = AddonLive.number("rvfaim.zoom", "Zoom with the sights up", SECTION, 1, 1.5f, 0.05f, 1.25f);
    static final LiveSettings.Number PISTOL_FROM_EYE = AddonLive.number("rvfaim.pistolFromEye", "Pistol's distance from the eye", SECTION,
        0.22f, 0.4f, 0.01f, HeldGun.PISTOL_FROM_EYE);
    static final LiveSettings.Number LARGER = AddonLive.number("rvfaim.larger", "Trial: gun larger and farther away", SECTION, 1, 2, 0.1f, 1);
    static final LiveSettings.Toggle LOG = AddonLive.toggle("rvfaim.log", "Write shots and frame cost to the log", SECTION, false);

    private static final Feel[] FEELS = Feel.values();
    private static final Handling[] HANDLINGS = Handling.values();

    static {
        ON.describe("A quick right click brings the gun's own sights to your eye in first person, and another lowers them. "
            + "Holding right click aims from the hip as before. With the sights up a shot goes where the front sight "
            + "points. Off, aiming is Viewpoint's own, at once.");
        FEEL.describe("Planted: the view comes all the way back after a shot. Earned: about half comes back and you pull "
            + "the rest down; long bursts settle. Raw: nearly all of it is yours to pull down.");
        HANDLING.describe("How quickly a gun comes up and how far it trails behind when you turn.");
        ZOOM.describe("How many times larger the world and the gun look with the sights up. 1 is no zoom.");
        PISTOL_FROM_EYE.describe("From your eye to the rear sight, in tiles. Nearer makes the pistol and your hands larger.");
        LARGER.describe("Looks the same, but nothing is cut off at the eye. Being tried out for scopes; leave it at 1.");
        LOG.describe("For finding problems: a line for each shot with the sights up, and what this costs a frame.");
        FEEL.enabledWhen(ON::get);
        HANDLING.enabledWhen(ON::get);
        ZOOM.enabledWhen(ON::get);
        PISTOL_FROM_EYE.enabledWhen(ON::get);
        LARGER.enabledWhen(ON::get);
    }

    static Feel feel() {
        return FEELS[Math.max(0, Math.min(FEELS.length - 1, FEEL.get()))];
    }

    static Handling handling() {
        return HANDLINGS[Math.max(0, Math.min(HANDLINGS.length - 1, HANDLING.get()))];
    }

    private Settings() {}
}
