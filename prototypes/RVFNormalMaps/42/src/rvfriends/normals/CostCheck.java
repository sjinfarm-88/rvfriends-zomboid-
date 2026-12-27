package rvfriends.normals;

import java.util.Arrays;
import java.util.Locale;
import viewpoint.platform.GpuParts;

final class CostCheck {
    private static final int WINDOWS = 20;
    private static final long WINDOW_NANOS = 1_000_000_000L, SETTLE_NANOS = 250_000_000L;

    private final double[] cardMs = new double[WINDOWS];
    private final int[] frames = new int[WINDOWS];
    private boolean running;
    private long started, markNanos, markedDraws, marks;

    boolean hidesMaps(long now) {
        boolean ticked = Settings.MEASURE.get();
        if (ticked && !running) {
            begin(now);
        }
        running = ticked;
        if (!running) {
            return false;
        }
        long passed = now - started;
        int window = (int) (passed / WINDOW_NANOS);
        if (window >= WINDOWS) {
            running = false;
            Settings.MEASURE.set(false);
            report();
            return false;
        }
        double card = GpuParts.newest(GpuParts.MODELS) + GpuParts.newest(GpuParts.LIGHT);
        if (passed % WINDOW_NANOS >= SETTLE_NANOS && !Double.isNaN(card)) {
            cardMs[window] += card;
            frames[window]++;
        }
        return window % 2 == 1;
    }

    void marked(int mappedDraws, long nanos) {
        if (running && mappedDraws > 0) {
            markedDraws += mappedDraws;
            markNanos += nanos;
            marks++;
        }
    }

    private void begin(long now) {
        Arrays.fill(cardMs, 0);
        Arrays.fill(frames, 0);
        markNanos = markedDraws = marks = 0;
        started = now;
        running = true;
        Log.say("measuring for 20 seconds: keep still");
    }

    private void report() {
        double[] shown = new double[WINDOWS / 2], extra = new double[WINDOWS / 2];
        for (int pair = 0; pair < extra.length; pair++) {
            shown[pair] = cardMs[2 * pair] / frames[2 * pair];
            extra[pair] = shown[pair] - cardMs[2 * pair + 1] / frames[2 * pair + 1];
        }
        double card = median(extra);
        if (Double.isNaN(card) || marks == 0) {
            Log.say(marks == 0 ? "nothing measured: no model with a map was in view" : "nothing measured: the card's timings did not arrive");
            return;
        }
        Log.say(String.format(Locale.ROOT, "cost: %.3f ms a frame on the graphics card (%.3f to %.3f over %d rounds; models and light take %.3f ms with maps shown), %.3f ms on the processor, %d mapped draws a frame",
                card, Arrays.stream(extra).min().getAsDouble(), Arrays.stream(extra).max().getAsDouble(), extra.length, median(shown), markNanos / 1e6 / marks, markedDraws / marks));
    }

    private static double median(double[] values) {
        double[] sorted = values.clone();
        Arrays.sort(sorted);
        int half = sorted.length / 2;
        return Double.isNaN(sorted[sorted.length - 1]) ? Double.NaN : (sorted[half - 1] + sorted[half]) / 2;
    }
}
