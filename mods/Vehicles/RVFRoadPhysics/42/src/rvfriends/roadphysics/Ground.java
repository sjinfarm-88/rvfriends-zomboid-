package rvfriends.roadphysics;

/** `peak` is the best grip of a good tire, `slide` the share left once it slides, `bend` the slip angle of the best grip, `roll` the drag of rolling. */
enum Ground {
    ASPHALT(0.81f, 0.65f, 0.80f, 8f, 0.013f),
    GRAVEL(0.50f, 0.46f, 1.10f, 16f, 0.025f),
    DIRT(0.60f, 0.35f, 0.88f, 14f, 0.030f),
    GRASS(0.45f, 0.26f, 0.85f, 14f, 0.050f),
    SAND(0.45f, 0.40f, 1.10f, 18f, 0.090f);

    private static final float SIXTY = 26.82f;
    private static final float SNOW = 0.28f;
    private static final float SNOW_WEAR = 0.24f;
    private static final float ICE = 0.12f;
    private static final float SNOW_ROLL = 0.035f;
    private static final float LOOSE_SLIDE = 0.93f;
    private static final float LOOSE_BEND = (float) Math.toRadians(14);

    private final float dry;
    private final float wet;
    private final float slide;
    private final float bend;
    private final float roll;

    Ground(float dry, float wet, float slide, float bendDegrees, float roll) {
        this.dry = dry;
        this.wet = wet;
        this.slide = slide;
        this.bend = (float) Math.toRadians(bendDegrees);
        this.roll = roll;
    }

    /** Rain, snow and ice go from 0 to 1; wear from 0, a new tire, to 1, a bald one. */
    float peak(float rain, float snow, float ice, float speed, float wear) {
        float grip = rain > 0f ? mix(dry, wet * film(speed, wear), rain) : dry;
        return mix(mix(grip, SNOW * (1f - SNOW_WEAR * wear), snow), ICE, ice);
    }

    private static float film(float speed, float wear) {
        float pace = Math.min(1.3f, speed / SIXTY);
        return 1f - (0.12f + 0.56f * wear * wear) * pace * pace;
    }

    float slide(float snow, float ice) {
        return mix(slide, LOOSE_SLIDE, Math.max(snow, ice));
    }

    float bend(float snow, float ice) {
        return mix(bend, LOOSE_BEND, Math.max(snow, ice));
    }

    float roll(float snow) {
        return roll + SNOW_ROLL * snow;
    }

    private static float mix(float from, float to, float share) {
        return from + (to - from) * share;
    }
}
