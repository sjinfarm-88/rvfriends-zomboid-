package rvf.walls;

import rvf.walls.Material.Family;
import rvf.walls.Material.Shape;

/**
 * Decides which piece stands in a place. Works on plain numbers, so it can be tried without the game.
 *
 * <p>A wall stands on the north or the west side of its square. End a is where its pattern starts, end b where it
 * stops; low and high are its west or north end and the other one.
 */
final class Plan {
    /** How a wall is finished: which side is outside, and whether plaster hides the frame. */
    enum Lining {
        BARE(""), ONE_SIDE("_p"), BOTH_SIDES("_pp");

        final String suffix;

        Lining(String suffix) {
            this.suffix = suffix;
        }
    }

    /** What the plan needs to know about a wall. finish 0 = no plaster; flipped = outside is the wall's own square. */
    record Wall(Material material, Lining lining, int finish, boolean flipped) {
        boolean carriesOn(Wall next) {
            return next != null
                && next.material.family() == material.family()
                && next.lining == lining
                && (next.flipped == flipped || lining == Lining.BOTH_SIDES);
        }
    }

    /** The map around a wall. Answers {@link #OTHER} for a wall that is not one of ours, null for no wall. */
    interface Map {
        Wall at(int x, int y, boolean north);
    }

    static final Wall OTHER = new Wall(new Material(null, Shape.WALL), Lining.BARE, 0, false);

    /** A model and where it goes: turned by quarter turns about the middle of the wall. */
    record Piece(String model, int turns) {
    }

    private Plan() {
    }

    static Piece piece(Map map, int x, int y, boolean north, Wall wall) {
        Family family = wall.material.family();
        boolean flipped = wall.flipped;
        int turns = north ? (flipped ? 2 : 0) : (flipped ? 1 : 3);
        int along = north ? x : y;
        boolean forward = turns < 2;
        int index = Math.floorMod(forward ? along : -along - 1, family.pattern);

        char low = end(map, wall, x, y, north, false);
        char high = end(map, wall, x, y, north, true);
        char a = forward ? low : high;
        char b = forward ? high : low;
        if (a != '0' && b != '0') {
            index = 1;
        }

        String set = family == Family.LOGS ? (north ? "n_" : "w_") : "";
        return new Piece(family.file() + '/' + set + wall.material.shape().file() + index + '_' + a + b + wall.lining.suffix, turns);
    }

    /**
     * How a wall ends at a corner point: 0 = runs on or dies into another wall, 1 = post, pier or crossing logs,
     * 2 = logs sawn off flush.
     */
    private static char end(Map map, Wall wall, int x, int y, boolean north, boolean high) {
        int px = north && high ? x + 1 : x;
        int py = !north && high ? y + 1 : y;
        Wall next = north ? map.at(high ? x + 1 : x - 1, y, true) : map.at(x, high ? y + 1 : y - 1, false);
        Wall before = north ? map.at(px, py - 1, false) : map.at(px - 1, py, true);
        Wall after = north ? map.at(px, py, false) : map.at(px, py, true);
        if (wall.carriesOn(next) || before != null && after != null) {
            return '0';
        }

        if (wall.material.family() != Family.LOGS) {
            return '1';
        }

        Wall crossing = before != null ? before : after;
        return crossing != null && crossing.material.family() == Family.LOGS && next == null ? '1' : '2';
    }
}
