package rvfriends.drivingview;

import viewpoint.platform.AddonLive;
import viewpoint.platform.LiveSettings;

final class Settings {
    static final String SECTION = "RVF/Driving view";

    static final LiveSettings.Toggle SEE_THROUGH =
        AddonLive.toggle("rvfdrive.seeThrough", "See through what you tow", SECTION, true);
    static final LiveSettings.Toggle HIDE_AROUND_CAMERA =
        AddonLive.toggle("rvfdrive.hideAroundCamera", "Hide what you tow when the camera is inside it", SECTION, true);
    static final LiveSettings.Number GLASS =
        AddonLive.number("rvfdrive.glass", "Faint glass where what you tow is hidden", SECTION, 0f, 2f, 0.1f, 1f);
    static final LiveSettings.Number SEE_THROUGH_WIDTH =
        AddonLive.number("rvfdrive.seeThroughWidth", "See-through width", SECTION, 1f, 4f, 0.1f, 2.4f);
    static final LiveSettings.Number SEE_THROUGH_SOFT_EDGE =
        AddonLive.number("rvfdrive.seeThroughSoftEdge", "See-through soft edge", SECTION, 0.1f, 1f, 0.05f, 0.35f);
    static final LiveSettings.Number SEAT_HEIGHT =
        AddonLive.number("rvfdrive.seatHeight", "Seat height in this vehicle", SECTION, -0.5f, 1f, 0.01f, 0f).unsaved();
    static final LiveSettings.Number LOOK_BACK_OUT =
        AddonLive.number("rvfdrive.lookBackOut", "Look back: how far out to the side", SECTION, 0.1f, 2f, 0.05f, 0.6f);
    static final LiveSettings.Number LOOK_BACK_FIELD =
        AddonLive.number("rvfdrive.lookBackField", "Look back: field of view", SECTION, 30f, 100f, 1f, 60f);
    static final LiveSettings.Toggle LOG =
        AddonLive.toggle("rvfdrive.log", "Write what the driving view does to the log", SECTION, false);

    static {
        SEE_THROUGH.describe("In third person, when a trailer or anything else you tow comes between the camera and "
            + "your vehicle, the hole Viewpoint already cuts to show you is made wide enough to see your vehicle and "
            + "the road through it. It works only while Viewpoint's \"Models near the camera dissolve\" (Camera, Third "
            + "person) is on. Your own vehicle, walls and people stay solid.");
        HIDE_AROUND_CAMERA.describe("In third person, when the camera ends up inside a trailer or anything else you "
            + "tow, that vehicle is left out of the picture with everyone and everything in it, so you see the road and "
            + "your vehicle instead of its inside walls. Its shadow stays on the road. Unlike the hole, this works whether "
            + "or not \"Models near the camera dissolve\" is on. While the camera is outside it, the hole is cut as "
            + "before.");
        GLASS.describe("While what you tow is hidden because the camera is inside it, its walls stay as faint glass, so you "
            + "still see where it is. 1 is the usual strength, 2 is twice that, 0 leaves nothing of it. Not drawn with a "
            + "Minecraft shader pack.");
        SEE_THROUGH_WIDTH.describe("How wide the hole is where it reaches your vehicle, in squares from its middle. "
            + "Viewpoint's own hole is 0.85.");
        SEE_THROUGH_SOFT_EDGE.describe("How much of the hole's width fades out instead of being cut clean: a small "
            + "number gives a sharp rim, a large one a soft, see-through trailer around a clear middle.");
        SEAT_HEIGHT.describe("How much higher (or lower) you sit in first person than Viewpoint places you, in the "
            + "kind of vehicle you are in now. Each kind keeps its own height; the W900 trucks start at 0.2. Left out in a "
            + "vehicle where Viewpoint's own seated eye height (Debug) is not 0.");
        LOOK_BACK_OUT.describe("How far beyond the side of your vehicle, or of the widest thing it tows, the "
            + "look-back view is taken from.");
        LOOK_BACK_FIELD.describe("How wide the look-back view is, in degrees from top to bottom.");
        LOG.describe("For finding problems: lines in console.txt when the seat height, the look-back view or the "
            + "see-through changes.");
        HIDE_AROUND_CAMERA.enabledWhen(SEE_THROUGH::get);
        GLASS.enabledWhen(() -> SEE_THROUGH.get() && HIDE_AROUND_CAMERA.get());
        SEE_THROUGH_WIDTH.enabledWhen(SEE_THROUGH::get);
        SEE_THROUGH_SOFT_EDGE.enabledWhen(SEE_THROUGH::get);
        SEAT_HEIGHT.enabledWhen(SeatHeight::seated);
    }

    private Settings() {}
}
