package jassimp;

import java.util.Set;

/** Stands in for the game's reader of model files: slow, and it hands over nothing. */
public final class Jassimp {
    private Jassimp() {
    }

    public static AiScene importFile(String file, Set<AiPostProcessSteps> steps) {
        try {
            Thread.sleep(300);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        }
        return null;
    }
}
