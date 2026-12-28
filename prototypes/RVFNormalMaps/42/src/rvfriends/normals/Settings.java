package rvfriends.normals;

import viewpoint.platform.LiveSettings;

final class Settings {
    static final LiveSettings.Toggle ON = LiveSettings.toggle("rvf.normalMaps", "Normal maps on 3D models", "World/Normal maps", true);
    static final LiveSettings.Toggle SURFACES = LiveSettings.toggle("rvf.surfaces", "Metal, shine and glow", "World/Normal maps", true);
    static final LiveSettings.Toggle SMOOTH = LiveSettings.toggle("rvf.smallerCopies", "Smooth textures on distant models", "World/Normal maps", true);
    static final LiveSettings.Toggle MEASURE = LiveSettings.toggle("rvf.normalMaps.measure", "Measure their frame cost", "World/Normal maps", false).unsaved();

    static {
        ON.describe("Light follows the fine relief baked for a model. Only models that ship a normal map change.");
        SURFACES.describe("Metal parts mirror the light in their own colour, and smooth parts shine. Only models that ship such a map change, and metal needs the Default shader pack.");
        SMOOTH.describe("Fine skin, cloth and metal detail glitters from a few metres, because the game makes no smaller copies of its models' pictures. This makes them.");
        MEASURE.describe("Tick it while you look at such a model: the relief blinks for 20 seconds, then the cost is in console.txt. It unticks itself.");
    }

    private Settings() {
    }
}
