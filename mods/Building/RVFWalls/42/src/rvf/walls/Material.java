package rvf.walls;

import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

/** What a built piece is made of and which part of a wall it is. */
record Material(Family family, Shape shape) {
    enum Shape {
        WALL, WINDOW, DOOR;

        String file() {
            return name().toLowerCase(Locale.ROOT);
        }
    }

    enum Family {
        WOOD1("wood", 4, "Wood", "Lvl1"), WOOD2("wood", 4, "Wood", "Lvl2"), WOOD3("wood", 4, "Wood", "Lvl3"),
        LOGS("logs", 3, "Log", ""), STONE("stone", 4, "Stone", ""),
        BRICK1("brick", 4, "Brick", "Lvl1"), BRICK2("brick", 4, "Brick", "Lvl2"),
        METAL1("metal", 4, "Metal", "Lvl1"), METAL2("metal", 4, "Metal", "Lvl2");

        /** The switch in the settings that this family listens to. */
        final String setting;

        /** How many squares pass before the pictures repeat. */
        final int pattern;
        private final String start;
        private final String finish;

        Family(String setting, int pattern, String start, String finish) {
            this.setting = setting;
            this.pattern = pattern;
            this.start = start;
            this.finish = finish;
        }

        String file() {
            return name().toLowerCase(Locale.ROOT);
        }

        boolean takesPlaster() {
            return this == WOOD3 || this == BRICK1 || this == BRICK2;
        }

        private boolean names(String recipe) {
            return recipe.startsWith(start) && recipe.endsWith(finish);
        }
    }

    private static final Map<String, Material> BY_RECIPE = new HashMap<>();
    private static final Map<String, Material> BY_SPRITE = new HashMap<>();
    private static final Set<String> CORNERS = new HashSet<>();

    static {
        for (List<String> words : Lists.built()) {
            Material material = named(words.getFirst());
            BY_RECIPE.put(words.getFirst(), material);
            words.subList(1, 3).forEach(sprite -> BY_SPRITE.put(sprite, material));
            CORNERS.addAll(words.subList(3, words.size()));
        }
    }

    private static Material named(String recipe) {
        Shape shape = recipe.contains("Window") ? Shape.WINDOW : recipe.contains("Door") ? Shape.DOOR : Shape.WALL;
        for (Family family : Family.values()) {
            if (family.names(recipe)) {
                return new Material(family, shape);
            }
        }

        throw new IllegalStateException("no material for the recipe " + recipe);
    }

    /** By the recipe the game saves with a wall, else by its picture, for walls that have lost their recipe. */
    static Material of(String recipe, String sprite) {
        Material material = recipe == null ? null : BY_RECIPE.get(recipe);
        return material != null ? material : BY_SPRITE.get(sprite);
    }

    static Set<String> sprites() {
        Set<String> all = new HashSet<>(BY_SPRITE.keySet());
        all.addAll(CORNERS);
        return all;
    }
}
