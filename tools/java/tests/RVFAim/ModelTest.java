package rvfriends.aim;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Random;

/** Checks of the kick and the carry on their own: no game, no Viewpoint. */
public class ModelTest {
    static final long SECOND = 1_000_000_000L, START = 5 * SECOND;
    static final double LASTS = 14, CLOSE = 1e-5;
    static final double[] RATES = {5, 8, 16, 30, 60, 144};
    static final double M9 = Cartridge.NINE_MM.climb(0.95, false), M16 = Cartridge.FIVE_FIFTY_SIX.climb(3.4, true);
    static int passed, failed;

    public static void main(String[] args) {
        kickSizes();
        for (Feel feel : Feel.values()) {
            samePathAtEveryRate(feel, "M9", tenShots(0.24), M9, false);
            samePathAtEveryRate(feel, "M16A2", tenShots(0.075), M16, true);
        }
        twoShotsInOneUpdate();
        pausesAndFreezesMoveNothing();
        pullingBackIsNotFought();
        badNumbersDoNoHarm();
        carryIsTheSameAtEveryRate();
        zoomIsTheSameForEveryView();
        System.out.printf("=== model: %d passed, %d failed ===%n", passed, failed);
        if (failed > 0) System.exit(1);
    }

    static void check(boolean ok, String what, Object... values) {
        if (ok) passed++; else failed++;
        System.out.println((ok ? "ok    " : "FAIL  ") + String.format(Locale.ROOT, what, values));
    }

    static void zoomIsTheSameForEveryView() {
        for (double degrees : new double[] {60, 80, 103}) {
            float seen = (float) Math.toRadians(degrees), zoomed = Zoom.narrowed(seen, 1.25);
            double larger = Math.tan(seen / 2) / Math.tan(zoomed / 2);
            check(Math.abs(larger - 1.25) < CLOSE, "at %.0f degrees the middle is %.4f times as large", degrees, larger);
        }
        check(Math.abs(Zoom.narrowed(1.2f, 1) - 1.2f) < CLOSE, "a zoom of 1 changes nothing");
    }

    static double[] tenShots(double apart) {
        double[] shots = new double[10];
        for (int i = 0; i < shots.length; i++) shots[i] = 0.013 + i * apart;
        return shots;
    }

    static List<Double> steps(double perSecond) {
        List<Double> times = new ArrayList<>();
        for (int i = 1; i / perSecond <= LASTS; i++) times.add(i / perSecond);
        return times;
    }

    static List<Double> unevenSteps(Random chance) {
        List<Double> times = new ArrayList<>();
        for (double time = 0; time < LASTS - 2; times.add(time)) time += 0.001 + 1.9 * chance.nextDouble() * chance.nextDouble();
        times.add(LASTS);
        return times;
    }

    /** Where the view, the muzzle and the push are at each of these times. */
    static List<double[]> path(List<Double> times, double[] shots, double climb, boolean stock, Feel feel) {
        Recoil recoil = new Recoil();
        recoil.advance(START, false, feel);
        Random side = new Random(4);
        List<double[]> path = new ArrayList<>();
        double up = 0, across = 0;
        int fired = 0;
        for (double time : times) {
            while (fired < shots.length && shots[fired] <= time) {
                recoil.add(Kick.of(START + (long) (shots[fired++] * SECOND), climb, stock, feel, 2 * side.nextDouble() - 1));
            }
            recoil.advance(START + (long) (time * SECOND), false, feel);
            up += recoil.turnUp();
            across += recoil.turnAcross();
            path.add(new double[] {up, across, recoil.flip(), recoil.push(), recoil.resting() ? 0 : 1});
        }
        return path;
    }

    /** The same in steps of a second, the longest that are safely no freeze. */
    static double[] at(double time, double[] shots, double climb, boolean stock, Feel feel) {
        List<Double> seconds = new ArrayList<>();
        for (double second = 1; second < time; second++) seconds.add(second);
        seconds.add(time);
        return path(seconds, shots, climb, stock, feel).get(seconds.size() - 1);
    }

    static void kickSizes() {
        check(Math.abs(M9 - 1.7) < 1e-9 && Math.abs(M16 - 0.8) < 1e-9, "M9 climbs %.2f degrees a shot, M16A2 %.2f", M9, M16);
        double magnum = Cartridge.FORTY_FOUR.climb(1.39, false), shotgun = Cartridge.TWELVE_GAUGE.climb(3.3, true);
        double battleRifle = Cartridge.THREE_OH_EIGHT.climb(4.5, true);
        check(magnum > M9 && shotgun > battleRifle && battleRifle > M16, ".44 %.2f, 12 gauge %.2f, .308 %.2f", magnum, shotgun, battleRifle);
    }

    static void samePathAtEveryRate(Feel feel, String gun, double[] shots, double climb, boolean stock) {
        List<List<Double>> plans = new ArrayList<>();
        for (double rate : RATES) plans.add(steps(rate));
        Random chance = new Random(9);
        for (int i = 0; i < 40; i++) plans.add(unevenSteps(chance));
        double worst = 0;
        boolean rests = true;
        for (List<Double> plan : plans) {
            List<double[]> path = path(plan, shots, climb, stock, feel);
            rests &= path.get(path.size() - 1)[4] == 0;
            for (int i = 0; i < plan.size(); i += 1 + plan.size() / 60) {
                double[] whole = at(plan.get(i), shots, climb, stock, feel);
                for (int k = 0; k < 4; k++) worst = Math.max(worst, Math.abs(whole[k] - path.get(i)[k]));
            }
        }
        check(worst < CLOSE && rests, "%s %s: the same path at every rate (%.1e apart), then still", feel, gun, worst);
    }

    static void twoShotsInOneUpdate() {
        double one = at(1, new double[] {0.01}, M9, false, Feel.RAW)[0], two = at(1, new double[] {0.01, 0.01}, M9, false, Feel.RAW)[0];
        check(Math.abs(two - 2 * one) < CLOSE, "two shots in one update are two kicks");
    }

    static void pausesAndFreezesMoveNothing() {
        Recoil recoil = new Recoil();
        recoil.advance(START, false, Feel.EARNED);
        recoil.add(Kick.of(START, M9, false, Feel.EARNED, 0));
        recoil.advance(START + SECOND / 10, false, Feel.EARNED);
        double flip = recoil.flip();
        recoil.advance(START + 2 * SECOND, true, Feel.EARNED);
        check(recoil.flip() == flip && recoil.turnUp() == 0, "a pause moves nothing");
        recoil.advance(START + 60 * SECOND, false, Feel.EARNED);
        check(recoil.flip() == flip && recoil.turnUp() == 0, "a freeze moves nothing");
    }

    static void pullingBackIsNotFought() {
        Recoil recoil = new Recoil();
        recoil.advance(START, false, Feel.EARNED);
        recoil.add(Kick.of(START, M9, false, Feel.EARNED, 0));
        double aim = 0, lowest = 0;
        for (int i = 1; i < 300; i++) {
            recoil.advance(START + i * SECOND / 60, false, Feel.EARNED);
            aim += recoil.turnUp();
            if (i > 6 && i < 40 && aim > 0) {
                double pull = Math.min(aim, Math.toRadians(0.2));
                aim -= pull;
                recoil.playerTurned(-pull, 0);
            }
            lowest = Math.min(lowest, aim);
        }
        check(lowest > -Math.toRadians(0.02), "pulling back to the mark stays on it");
    }

    static void badNumbersDoNoHarm() {
        Recoil recoil = new Recoil();
        recoil.advance(START, false, Feel.EARNED);
        recoil.add(new Kick(START, Double.NaN, Double.NaN, Double.POSITIVE_INFINITY, 0));
        recoil.advance(START + SECOND / 10, false, Feel.EARNED);
        recoil.advance(START + SECOND / 5, false, Feel.EARNED);
        check(Double.isFinite(recoil.flip()) && Float.isFinite(recoil.turnUp()), "a kick that is no number does no harm");
    }

    static void carryIsTheSameAtEveryRate() {
        double raise = Handling.BALANCED.raiseSeconds(false, 5);
        for (double rate : RATES) {
            Carry carry = new Carry();
            int steps = 0;
            for (; carry.raised() < 1; steps++) carry.advance(1 / rate, true, raise, false, Handling.BALANCED, 0, 0, 0, 0);
            for (int i = 0; i < rate; i++) carry.advance(1 / rate, true, raise, true, Handling.BALANCED, Math.PI / rate, 0, 0.01, 0);
            check(Math.abs(steps / rate - raise) <= 1 / rate + 1e-9 && Math.abs(carry.trailAcross()) <= Carry.MOST_ACROSS,
                "%.0f updates a second: up in %.2f s, trails %.1f degrees", rate, steps / rate, Math.toDegrees(carry.trailAcross()));
        }
    }
}
