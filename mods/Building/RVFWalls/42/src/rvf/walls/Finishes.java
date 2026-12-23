package rvf.walls;

import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

/** Which plaster, paint or wallpaper a sprite stands for: 1 to 22, or 0 for a wall without plaster. */
final class Finishes {
    /** One step to the side per finish: far too little to see, enough for the shader to tell them apart. */
    private static final float STEP = 0.0004F;
    private static final int COUNT = 22;
    private static final Map<String, Integer> BY_SPRITE = new HashMap<>();

    static {
        for (List<String> words : Lists.finishes()) {
            int finish = Integer.parseInt(words.getFirst());
            words.subList(1, words.size()).forEach(sprite -> BY_SPRITE.put(sprite, finish));
        }
    }

    private Finishes() {
    }

    static int of(String sprite) {
        return BY_SPRITE.getOrDefault(sprite, 0);
    }

    static Set<String> sprites() {
        return BY_SPRITE.keySet();
    }

    /** Finishes 1..22 stand at -11..-1 and 1..11 steps. 0 keeps its place, so the shader leaves it alone. */
    static float shift(int finish) {
        int half = COUNT / 2;
        return finish == 0 ? 0 : STEP * (finish <= half ? finish - half - 1 : finish - half);
    }
}
