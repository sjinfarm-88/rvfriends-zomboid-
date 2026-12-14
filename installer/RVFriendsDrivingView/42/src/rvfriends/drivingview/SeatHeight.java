package rvfriends.drivingview;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.util.Map;
import java.util.Properties;

import zombie.ZomboidFileSystem;

/** How much higher than Viewpoint's own seat position the first-person view sits, kept for each kind of vehicle. */
final class SeatHeight {
    static final String FILE = "rvfriends-driving-view.properties";
    static final long SETTLED_NANOS = 1_000_000_000L;
    private static final Map<String, Float> SHIPPED =
        Map.of("Base.SemiTruck", 0.2f, "Base.SemiTruckLite", 0.2f, "Base.SemiTruck_mil", 0.2f);

    private static Properties kept;
    private static String sittingIn;
    private static float shown;
    private static boolean changed;
    private static long askedNanos, changedNanos;
    private static volatile long seatedNanos = System.nanoTime() - 2 * SETTLED_NANOS;

    /** Viewpoint asks on the game's main thread, every frame the player sits in a vehicle. */
    static float raise(String vehicle, long now) {
        if (!vehicle.equals(sittingIn) || now - askedNanos > SETTLED_NANOS) sitDown(vehicle);
        askedNanos = seatedNanos = now;
        float slider = Settings.SEAT_HEIGHT.get();
        if (slider != shown) {
            shown = slider;
            changed = true;
            changedNanos = now;
        } else if (changed && now - changedNanos > SETTLED_NANOS) {
            keep();
        }
        return slider;
    }

    static boolean seated() {
        return System.nanoTime() - seatedNanos < SETTLED_NANOS;
    }

    private static void sitDown(String vehicle) {
        if (changed) keep();
        sittingIn = vehicle;
        String own = kept().getProperty(vehicle);
        Float shipped = SHIPPED.get(vehicle);
        float height = own != null ? number(own) : Float.NaN;
        boolean ownHeight = !Float.isNaN(height);
        Settings.SEAT_HEIGHT.set(ownHeight ? height : shipped != null ? shipped : 0f);
        shown = Settings.SEAT_HEIGHT.get();
        Trace.seated(vehicle, shown, ownHeight ? "kept in " + FILE : shipped != null ? "this add-on's own" : "none set");
    }

    private static void keep() {
        changed = false;
        kept().setProperty(sittingIn, Float.toString(Math.round(shown * 100f) / 100f));
        try (FileOutputStream out = new FileOutputStream(file())) {
            kept.store(out, "RVFriends Driving View: seat height by kind of vehicle, in squares above Viewpoint's own");
            Trace.keptSeat(sittingIn, shown);
        } catch (Exception problem) {
            DrivingView.say("could not write " + file() + ": " + problem);
        }
    }

    private static Properties kept() {
        if (kept != null) return kept;
        kept = new Properties();
        File file = file();
        if (file.isFile()) {
            try (FileInputStream in = new FileInputStream(file)) {
                kept.load(in);
            } catch (Exception problem) {
                DrivingView.say("could not read " + file + ": " + problem);
            }
        }
        return kept;
    }

    private static float number(String text) {
        try {
            return Float.parseFloat(text.trim());
        } catch (NumberFormatException notANumber) {
            return Float.NaN;
        }
    }

    private static File file() {
        return new File(ZomboidFileSystem.instance.getCacheDir(), FILE);
    }

    private SeatHeight() {}
}
