package rvfriends.compat;

import viewpoint.light.LampFixture;
import viewpoint.render.FrameContext;
import viewpoint.render.SceneData;
import zombie.core.properties.IsoPropertyType;
import zombie.core.properties.PropertyContainer;
import zombie.iso.IsoLightSource;

/** Viewpoint hangs the neon tubes of roof edges in the sky and lights the air round each piece of neon like a street lamp. */
public final class NeonLamps {
    static final String TILE_NAME = "Neon Light";
    /** Squares above the floor. Tubes under a roof edge (FasciaEdge, drawn at 2.39) stay at a wall lamp's 2.0, or the wall below goes dark; the 0.01 tells them apart. */
    static final float LOW_TUBE = 0.10f, HIGH_TUBE = 2.01f;
    static final float AIR_GLOW_BY_DAY = 0f, AIR_GLOW_AT_NIGHT = 0.12f;

    private static final int STRENGTH = 7, RISE = 10, FLOATS_PER_LAMP = 20;

    private static final int[] dimmed = new int[64];
    private static final float[] strengths = new float[dimmed.length];
    private static int count;
    private static volatile boolean off;
    private static boolean said;

    public static LampFixture fixture(IsoLightSource light, LampFixture fixture) {
        if (off || fixture == null) return fixture;
        try {
            PropertyContainer tile = tileOf(light);
            if (tile == null || !TILE_NAME.equals(tile.get(IsoPropertyType.CUSTOM_NAME))) return fixture;
            if (!said) System.out.println(CallSiteFixes.TAG + "neon lamps now glow at their tubes in Viewpoint");
            said = true;
            return new LampFixture(fixture.x(), fixture.y(), tile.has(IsoPropertyType.FASCIA_EDGE) ? HIGH_TUBE : LOW_TUBE);
        } catch (Throwable t) {
            stop(t);
            return fixture;
        }
    }

    private static PropertyContainer tileOf(IsoLightSource light) {
        return light.switches.isEmpty() ? null : light.switches.get(0).getProperties();
    }

    /** Only the light in the air is weakened: the lamps get their strength back before anything else is drawn. */
    public static void beforeAir(Object frame) {
        if (off) return;
        try {
            dim(((FrameContext) frame).scene);
        } catch (Throwable t) {
            stop(t);
        }
    }

    public static void afterAir(Object frame) {
        if (count == 0) return;
        float[] lamps = ((FrameContext) frame).scene.lights;
        while (count > 0) lamps[dimmed[--count]] = strengths[count];
    }

    private static void dim(SceneData scene) {
        float[] lamps = scene.lights;
        if (lamps.length != scene.lightKeys.length * FLOATS_PER_LAMP) throw new IllegalStateException("Viewpoint keeps its lamps in another form");
        float glow = AIR_GLOW_BY_DAY + (AIR_GLOW_AT_NIGHT - AIR_GLOW_BY_DAY) * Math.max(0f, Math.min(1f, scene.night));
        for (int lamp = 0; lamp < scene.lightCount && count < dimmed.length; lamp++) {
            int at = lamp * FLOATS_PER_LAMP;
            if (lamps[at + RISE] != LOW_TUBE && lamps[at + RISE] != HIGH_TUBE) continue;
            dimmed[count] = at + STRENGTH;
            strengths[count++] = lamps[at + STRENGTH];
            lamps[at + STRENGTH] *= glow;
        }
    }

    private static void stop(Throwable t) {
        off = true;
        System.out.println(CallSiteFixes.TAG + "neon lamps stay as Viewpoint places them: " + t);
    }

    private NeonLamps() {}
}
