package rvfriends.recoil;

import java.util.Locale;
import java.util.Random;
import java.util.function.DoubleSupplier;

/** Checks of the recoil model on its own: no game, no Viewpoint. */
public class ModelTest {
    static final double RETURNED = 0.7;
    static int passed, failed;

    public static void main(String[] args) throws Exception {
        sameResultAtEveryFrameRate();
        neverGrows();
        longFireStaysBounded();
        longFrameDropsTheKick();
        badNumbersAreIgnored();
        playerPullingDownPaysTheReturnOff();
        swallowedTurnsLeaveNothingOwed();
        kickSizes();
        shotsFromAnotherThread();
        if (args.length > 0 && args[0].equals("curves")) curves();
        System.out.println("=== model: " + passed + " passed, " + failed + " failed ===");
        System.exit(failed == 0 ? 0 : 1);
    }

    /** The view after one kick, with every turn applied in full and the player's hands off the mouse. */
    static final class Run {
        final Climb climb = new Climb();
        double viewYaw, viewPitch, highest, biggestTurn, seconds;
        int frames;
        boolean finite = true;

        void frame(double dt, double playerYaw, double playerPitch) {
            viewYaw += playerYaw;
            viewPitch += playerPitch;
            if (climb.step(dt, playerYaw, playerPitch)) {
                viewYaw += climb.turnYaw;
                viewPitch += climb.turnPitch;
                biggestTurn = Math.max(biggestTurn, Math.hypot(climb.turnYaw, climb.turnPitch));
                finite &= Double.isFinite(climb.turnYaw) && Double.isFinite(climb.turnPitch);
            }
            highest = Math.max(highest, viewPitch);
            seconds += dt;
            frames++;
        }

        void untilRest(DoubleSupplier dt, double atMostSeconds) {
            double stopAt = seconds + atMostSeconds;
            while (climb.moving() && seconds < stopAt) frame(dt.getAsDouble(), 0, 0);
        }
    }

    static void sameResultAtEveryFrameRate() {
        double kick = 2.0, kept = kick * (1 - RETURNED);
        for (double fps : new double[] {3, 5, 8, 10, 12, 14, 16.4, 20, 30, 60, 75, 144, 500, 5000}) {
            Run run = new Run();
            run.climb.kick(0.5, kick, RETURNED);
            run.untilRest(() -> 1 / fps, 30);
            check(String.format(Locale.ROOT, "%6.1f frames a second: a 2.00 kick ends %.3f up (wanted %.3f), peak %.3f, at rest after %.2f s",
                    fps, run.viewPitch, kept, run.highest, run.seconds),
                !run.climb.moving() && near(run.viewPitch, kept, 0.02) && run.highest <= kick + 1e-9 && run.finite);
            check(String.format(Locale.ROOT, "%6.1f frames a second: sideways 0.50 ends %.3f", fps, run.viewYaw),
                near(run.viewYaw, 0.5 * (1 - RETURNED), 0.02));
        }
        Random random = new Random(7);
        Run uneven = new Run();
        uneven.climb.kick(0, kick, RETURNED);
        uneven.untilRest(() -> 0.001 + random.nextDouble() * 0.2, 30);
        check(String.format(Locale.ROOT, "frames of 1 to 201 ms at random: ends %.3f up, peak %.3f", uneven.viewPitch, uneven.highest),
            !uneven.climb.moving() && near(uneven.viewPitch, kept, 0.02) && uneven.highest <= kick + 1e-9);
    }

    /** The frame times that sent Recoil & ADS's recoil out of control (61 ms a frame and slower), and every other one. */
    static void neverGrows() {
        boolean ok = true;
        double worstPeak = 0;
        for (double dt = 1e-6; dt <= Climb.LONGEST_FRAME_SECONDS; dt *= 1.07) {
            Run run = new Run();
            run.climb.kick(-0.7, 3.0, RETURNED);
            double before = Double.MAX_VALUE;
            for (int i = 0; i < 400 && run.climb.moving(); i++) {
                double dtNow = dt;
                run.frame(dtNow, 0, 0);
                double left = Math.abs(run.viewPitch - 3.0 * (1 - RETURNED));
                if (run.seconds > 5 * Climb.RISE_SECONDS + dt) ok &= left <= before + 1e-9;
                before = left;
            }
            ok &= run.finite && run.highest <= 3.0 + 1e-9 && run.viewPitch >= -1e-9;
            worstPeak = Math.max(worstPeak, run.highest);
        }
        check(String.format(Locale.ROOT, "any frame time from 0.001 ms to 500 ms: the aim never passes the kick (highest %.3f of 3.00) "
            + "and only settles afterwards", worstPeak), ok);
    }

    static void longFireStaysBounded() {
        Random random = new Random(11);
        Run run = new Run();
        double sinceShot = 0, shots = 0;
        boolean bounded = true;
        while (run.seconds < 120) {
            double dt = random.nextDouble() < 0.1 ? 0.06 + random.nextDouble() * 0.3 : 0.005 + random.nextDouble() * 0.03;
            sinceShot += dt;
            while (sinceShot >= 0.05) {
                sinceShot -= 0.05;
                run.climb.kick(Kick.driftDegrees(3.6, random), 3.6, RETURNED);
                shots++;
            }
            run.frame(dt, 0, 0);
            bounded &= run.biggestTurn <= Climb.MOST_RISING + Climb.MOST_OWED;
        }
        run.untilRest(() -> 0.0133, 10);
        check(String.format(Locale.ROOT, "%.0f of the hardest kicks at 20 a second with stutters: every frame's turn stays bounded "
            + "(biggest %.2f), all numbers finite, at rest %.1f s after the last shot", shots, run.biggestTurn, run.seconds - 120),
            bounded && run.finite && !run.climb.moving());
    }

    static void longFrameDropsTheKick() {
        Climb climb = new Climb();
        climb.kick(1, 2, RETURNED);
        boolean played = climb.step(1.0, 0, 0);
        check(String.format(Locale.ROOT, "a 1 s frame plays the kick out: turned %.3f, %.3f still to come back", climb.turnPitch,
            2 * RETURNED + climb.turnPitch - 2), played && near(climb.turnPitch, 2 - 2 * RETURNED * -Math.expm1(-1 / Climb.RETURN_SECONDS), 0.05));
        climb = new Climb();
        climb.kick(1, 2, RETURNED);
        boolean turned = climb.step(Climb.LONGEST_FRAME_SECONDS + 0.001, 0, 0);
        check("a frame longer than 5 s drops the kick instead of playing it late",
            !turned && !climb.moving() && climb.turnYaw == 0 && climb.turnPitch == 0);
        climb.kick(1, 2, RETURNED);
        check("a negative frame time drops it too", !climb.step(-0.01, 0, 0) && !climb.moving());
    }

    static void badNumbersAreIgnored() {
        Climb climb = new Climb();
        climb.kick(Double.NaN, 1, RETURNED);
        climb.kick(1, Double.POSITIVE_INFINITY, RETURNED);
        climb.kick(1, 1, Double.NaN);
        climb.kick(1, 1, 1.5);
        check("a kick that is not a number, or with an impossible share to return, is ignored", !climb.moving());
        climb.kick(0, 1, RETURNED);
        check("a frame time that is not a number puts the model to rest", !climb.step(Double.NaN, 0, 0) && !climb.moving());
        climb.kick(0, 1, RETURNED);
        boolean turned = climb.step(0.02, Double.NaN, Double.NaN);
        check("a look reading that is not a number changes nothing: turn " + climb.turnPitch,
            turned && Double.isFinite(climb.turnPitch) && climb.turnPitch > 0);
        Climb huge = new Climb();
        huge.kick(1e300, 1e300, RETURNED);
        huge.kick(1e300, 1e300, RETURNED);
        huge.step(0.02, 0, 0);
        check("an absurd kick is cut to the most that may rise: turn " + huge.turnPitch,
            Double.isFinite(huge.turnPitch) && huge.turnPitch <= Climb.MOST_RISING);
    }

    static void playerPullingDownPaysTheReturnOff() {
        Run held = new Run();
        held.climb.kick(0, 2.0, RETURNED);
        double pulled = 0;
        while (held.climb.moving() && held.seconds < 10) {
            double pull = pulled > -2.0 ? -0.133 : 0;
            pulled += pull;
            held.frame(0.0133, 0, pull);
        }
        check(String.format(Locale.ROOT, "player pulls down %.2f while a 2.00 kick plays: the view ends %.3f from where it began "
            + "(left alone the return would take it to %.2f)", -pulled, held.viewPitch, 2.0 + pulled - 2.0 * RETURNED),
            held.viewPitch > -0.35 && held.viewPitch < 0.05);

        Run pushed = new Run();
        pushed.climb.kick(0, 2.0, RETURNED);
        double lifted = 0;
        while (pushed.climb.moving() && pushed.seconds < 10) {
            double lift = lifted < 1.0 ? 0.0625 : 0;
            lifted += lift;
            pushed.frame(0.0133, 0, lift);
        }
        check(String.format(Locale.ROOT, "player pushes %.2f up meanwhile: the return is unchanged, view ends %.3f (wanted %.3f)",
            lifted, pushed.viewPitch, lifted + 2.0 * (1 - RETURNED)), near(pushed.viewPitch, lifted + 2.0 * (1 - RETURNED), 0.02));

        boolean never = true;
        Random random = new Random(3);
        for (int i = 0; i < 100000; i++) {
            double owed = (random.nextDouble() - 0.5) * 20, moved = (random.nextDouble() - 0.5) * 20;
            double left = new Climb.Paid().apply(owed, moved);
            never &= Math.abs(left) <= Math.abs(owed) && left * owed >= 0;
        }
        check("the player's own turning against the kick only ever lowers what is owed, and never past zero", never);

        Run wobbly = new Run();
        wobbly.climb.kick(0, 2.0, RETURNED);
        int frame = 0;
        while (wobbly.climb.moving() && wobbly.seconds < 10) wobbly.frame(0.0133, 0, (frame++ % 2 == 0) ? -0.05 : 0.05);
        check(String.format(Locale.ROOT, "a look that wobbles down and up evenly still gets the whole return: view ends %.3f (wanted %.3f)",
            wobbly.viewPitch, 2.0 * (1 - RETURNED)), near(wobbly.viewPitch, 2.0 * (1 - RETURNED), 0.03));

        Climb.Paid paid = new Climb.Paid();
        double owed = paid.apply(1.0, -0.4);
        owed = paid.apply(owed, 0.25);
        double after = paid.apply(owed, 5);
        check(String.format(Locale.ROOT, "turning back after paying owes it again, no more than was paid: %.2f then %.2f owed", owed, after),
            near(owed, 0.85, 1e-12) && near(after, 1.0, 1e-12));

        Climb.Paid sides = new Climb.Paid();
        double right = sides.apply(1.0, -0.8);
        double left = sides.apply(right - 2.0, 0.3);
        double wobbledBack = sides.apply(left, -0.3);
        check(String.format(Locale.ROOT, "a pay-off made against a kick to one side is kept apart from one against the other side: %.2f, then %.2f, back to %.2f",
            right, left, wobbledBack), near(right, 0.2, 1e-12) && near(left, -1.5, 1e-12) && near(wobbledBack, -1.8, 1e-12));
    }

    static void swallowedTurnsLeaveNothingOwed() {
        Climb climb = new Climb();
        climb.kick(0, 2.0, RETURNED);
        double sent = 0, back = 0, lastTurn = 0;
        for (int i = 0; i < 2000 && climb.moving(); i++) {
            if (!climb.step(0.0133, 0, -lastTurn)) break;
            lastTurn = climb.turnPitch;
            sent += climb.turnPitch;
            if (climb.turnPitch < 0) back -= climb.turnPitch;
        }
        check(String.format(Locale.ROOT, "when the look ignores every turn, nothing is owed back later: sent %.3f in all, %.3f of it downward",
            sent, back), !climb.moving() && back < 0.01 && sent > 1.5);
    }

    static void kickSizes() {
        check("recoil delay 12 (pistol) climbs " + Kick.climbDegrees(12, 1, 1), near(Kick.climbDegrees(12, 1, 1), 1.44, 1e-9));
        check("recoil delay 30 (shotgun) climbs " + Kick.climbDegrees(30, 1, 1), near(Kick.climbDegrees(30, 1, 1), 3.6, 1e-9));
        check("a fire mode share of 0.4 kicks 0.4 as hard: " + Kick.climbDegrees(15, 1, 0.4), near(Kick.climbDegrees(15, 1, 0.4), 0.72, 1e-9));
        double mp5Single = Kick.climbDegrees(15, 0.7, 1), mp5Auto = Kick.climbDegrees(15, 0.7, 0.4);
        check("the MP5 for Trevor's character on 2026-12-18 (1.26 a single shot) kicks " + mp5Auto + " a shot in Auto (0.76 in 1.1.0)",
            near(mp5Single, 1.26, 0.005) && near(mp5Auto, 0.50, 0.005));
        check("a recoil delay near 0 still kicks like the lightest pistol: " + Kick.climbDegrees(0, 1, 1),
            near(Kick.climbDegrees(0, 1, 1), 1.2, 1e-9));
        check("an absurd recoil delay is capped: " + Kick.climbDegrees(100000, 1, 1), near(Kick.climbDegrees(100000, 1, 1), 4.8, 1e-9));
        check("a negative one too: " + Kick.climbDegrees(-5, 1, 1), near(Kick.climbDegrees(-5, 1, 1), 1.2, 1e-9));
        check("the shooter's share scales the kick: " + Kick.climbDegrees(12, 0.74, 1), near(Kick.climbDegrees(12, 0.74, 1), 1.0656, 1e-9));
        check("Aiming 0 and Strength 5 leave the kick as the gun gives it", near(Kick.shooterShare(0, 5, false), 1, 1e-12));
        check("Aiming 10 and Strength 10 soften it to " + Kick.shooterShare(10, 10, false), near(Kick.shooterShare(10, 10, false), 0.5625, 1e-12));
        check("no Aiming and no Strength harden it to " + Kick.shooterShare(0, 0, false), near(Kick.shooterShare(0, 0, false), 1.25, 1e-12));
        check("a full other hand adds 30%", near(Kick.shooterShare(0, 5, true), 1.3, 1e-12));
        check("Auto, Burst, RealAuto and RealBurst are rapid fire; Single, RealSingle, Bore and no mode are not",
            Kick.rapidFire("Auto") && Kick.rapidFire("Burst") && Kick.rapidFire("RealAuto") && Kick.rapidFire("RealBurst")
                && !Kick.rapidFire("Single") && !Kick.rapidFire("RealSingle") && !Kick.rapidFire("Bore") && !Kick.rapidFire(null));
        Random random = new Random(5);
        double least = 1, most = -1;
        for (int i = 0; i < 100000; i++) {
            double drift = Kick.driftDegrees(2.0, random) / 2.0;
            least = Math.min(least, drift);
            most = Math.max(most, drift);
        }
        check(String.format(Locale.ROOT, "sideways drift stays within 35%% of the climb, either way: %.3f to %.3f", least, most),
            least >= -Kick.MOST_DRIFT_SHARE && most <= Kick.MOST_DRIFT_SHARE && least < -0.3 && most > 0.3);
    }

    static void shotsFromAnotherThread() throws Exception {
        Climb climb = new Climb();
        Thread shooter = new Thread(() -> {
            Random random = new Random(1);
            for (int i = 0; i < 200000; i++) climb.kick(Kick.driftDegrees(1, random), 1, RETURNED);
        });
        shooter.start();
        boolean finite = true;
        while (shooter.isAlive()) {
            if (climb.step(0.001, 0, 0)) finite &= Double.isFinite(climb.turnYaw) && Double.isFinite(climb.turnPitch);
        }
        shooter.join();
        for (int i = 0; i < 100000 && climb.moving(); i++) climb.step(0.0133, 0, 0);
        check("200000 kicks from the game thread while the render thread steps: finite, and at rest afterwards",
            finite && !climb.moving());
    }

    static void curves() {
        curve("pistol, one shot (recoil delay 12)", new double[] {0}, Kick.climbDegrees(12, 1, 1), 1 / 75.0);
        curve("hunting rifle, one shot (recoil delay 23)", new double[] {0}, Kick.climbDegrees(23, 1, 1), 1 / 75.0);
        curve("shotgun, one shot (recoil delay 30)", new double[] {0}, Kick.climbDegrees(30, 1, 1), 1 / 75.0);
        double[] burst = new double[10];
        for (int i = 0; i < 10; i++) burst[i] = i * 0.1;
        curve("assault rifle, 10 shots of auto fire at 10 a second (recoil delay 15)", burst, Kick.climbDegrees(15, 1, 0.4), 1 / 75.0);
        curve("the same burst at 12 frames a second", burst, Kick.climbDegrees(15, 1, 0.4), 1 / 12.0);
        double[] pistol = {0, 0.35, 0.7, 1.05, 1.4};
        curve("pistol, 5 quick shots", pistol, Kick.climbDegrees(12, 1, 1), 1 / 75.0);
    }

    static void curve(String title, double[] shotTimes, double kick, double dt) {
        Run run = new Run();
        int next = 0;
        StringBuilder line = new StringBuilder();
        double nextPrint = 0;
        while (run.seconds < shotTimes[shotTimes.length - 1] + 2.0) {
            while (next < shotTimes.length && shotTimes[next] <= run.seconds + 1e-9) {
                run.climb.kick(0, kick, RETURNED);
                next++;
            }
            run.frame(dt, 0, 0);
            if (run.seconds >= nextPrint) {
                line.append(String.format(Locale.ROOT, " %.2f", run.viewPitch));
                nextPrint += 0.1;
            }
        }
        System.out.printf(Locale.ROOT, "  curve %s: kick %.2f each, peak %.2f, ends %.2f%n    every 0.1 s:%s%n",
            title, kick, run.highest, run.viewPitch, line);
    }

    static boolean near(double a, double b, double tolerance) {
        return Math.abs(a - b) <= tolerance;
    }

    static void check(String what, boolean ok) {
        if (ok) passed++;
        else failed++;
        System.out.println((ok ? "  ok  " : "  FAIL  ") + what);
    }
}
