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
        LOG.describe("For finding problems: a line for each shot with the sights up, and what this costs a frame.");
        FEEL.enabledWhen(ON::get);
        HANDLING.enabledWhen(ON::get);
    }

    static Feel feel() {
        return FEELS[Math.max(0, Math.min(FEELS.length - 1, FEEL.get()))];
    }

    static Handling handling() {
        return HANDLINGS[Math.max(0, Math.min(HANDLINGS.length - 1, HANDLING.get()))];
    }

    private Settings() {}
}
