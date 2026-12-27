package rvfriends.roadphysics;

enum Ground {
    ASPHALT(0.81f, 0.65f, 0.80f, 8f, 0.013f),
    GRAVEL(0.50f, 0.46f, 1.10f, 16f, 0.025f),
    DIRT(0.60f, 0.35f, 0.88f, 14f, 0.030f),
    GRASS(0.45f, 0.26f, 0.85f, 14f, 0.050f),
    SAND(0.45f, 0.40f, 1.10f, 18f, 0.090f);

    private static final float SIXTY = 26.82f;
    private static final float SNOW = 0.28f;
    private static final float SNOW_BALDNESS = 0.24f;
    private static final float ICE = 0.12f;
    private static final float SNOW_ROLLING_DRAG = 0.035f;
    private static final float LOOSE_SLIDING_SHARE = 0.93f;
    private static final float LOOSE_BEST_SLIP = (float) Math.toRadians(14);

    private final float dry;
    private final float wet;
    private final float slidingShare;
    private final float bestSlip;
    private final float rollingDrag;

    Ground(float dry, float wet, float slidingShare, float bestSlipDegrees, float rollingDrag) {
        this.dry = dry;
        this.wet = wet;
        this.slidingShare = slidingShare;
        this.bestSlip = (float) Math.toRadians(bestSlipDegrees);
        this.rollingDrag = rollingDrag;
    }

    float peak(float rain, float snow, float ice, float speed, float baldness) {
        float grip = rain > 0f ? mix(dry, wet * film(speed, baldness), rain) : dry;
        return mix(mix(grip, SNOW * (1f - SNOW_BALDNESS * baldness), snow), ICE, ice);
    }

    private static float film(float speed, float baldness) {
        float pace = Math.min(1.3f, speed / SIXTY);
        return 1f - (0.12f + 0.56f * baldness * baldness) * pace * pace;
    }

    float slidingShare(float snow, float ice) {
        return mix(slidingShare, LOOSE_SLIDING_SHARE, Math.max(snow, ice));
    }

    float bestSlip(float snow, float ice) {
        return mix(bestSlip, LOOSE_BEST_SLIP, Math.max(snow, ice));
    }

    float rollingDrag(float snow) {
        return rollingDrag + SNOW_ROLLING_DRAG * snow;
    }

    private static float mix(float from, float to, float share) {
        return from + (to - from) * share;
    }
}
