package rvf.walls;

import java.util.HashMap;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import rvf.walls.Plan.Piece;

/** The doors a player can build. Each has four sprites in a row: west, north, west open, north open. */
enum Door {
    WOOD1("WoodenDoorLvl1", "carpentry_01_", 48), WOOD2("WoodenDoorLvl2", "carpentry_01_", 52), WOOD3("WoodenDoorLvl3", "carpentry_01_", 56),
    METAL1("MetalDoorLvl1", "fixtures_doors_01_", 68), METAL2("MetalDoorLvl2", "fixtures_doors_01_", 52);

    private static final Map<String, Door> BY_RECIPE = new HashMap<>();
    private static final Map<String, Door> BY_SPRITE = new HashMap<>();

    static {
        for (Door door : values()) {
            BY_RECIPE.put(door.recipe, door);
            for (int i = 0; i < 4; i++) {
                BY_SPRITE.put(door.sheet + (door.first + i), door);
            }
        }
    }

    private final String recipe;
    private final String sheet;
    private final int first;

    Door(String recipe, String sheet, int first) {
        this.recipe = recipe;
        this.sheet = sheet;
        this.first = first;
    }

    static Door of(String recipe, String sprite) {
        Door door = recipe == null ? null : BY_RECIPE.get(recipe);
        return door != null ? door : BY_SPRITE.get(sprite);
    }

    static Set<String> sprites() {
        return BY_SPRITE.keySet();
    }

    /** The game hangs doors at the north or west jamb and swings them into their own square: jamb a or b, opening inward i or outward o. */
    Piece piece(boolean open, boolean north, boolean flipped) {
        String jamb = north == flipped ? "b" : "a";
        return new Piece("doors/" + name().toLowerCase(Locale.ROOT) + (open ? "_open_" : "_shut_") + jamb + (flipped ? "o" : "i"), Plan.turns(north, flipped));
    }
}
