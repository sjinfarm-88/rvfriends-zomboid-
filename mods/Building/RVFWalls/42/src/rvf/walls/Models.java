package rvf.walls;

import java.util.HashMap;
import java.util.Map;
import rvf.walls.Plan.Piece;
import viewpoint.api.AddonModels;
import viewpoint.api.models.ModelRef;

/** Hands out one reference for each model, quarter turn, side of the square and finish. */
final class Models {
    private record Key(String model, int turns, boolean north, int finish) {
    }

    private final AddonModels host;
    private final Map<Key, ModelRef> known = new HashMap<>();
    /** A speck inside the corner post, in place of the game's own corner piece. */
    final ModelRef speck;

    Models(AddonModels host) {
        this.host = host;
        this.speck = host.model("speck", 0, -0.5F, -0.5F, 0, 1);
    }

    /** A north wall stands half a square north of the middle, a west wall half a square west of it. */
    ModelRef get(Piece piece, boolean north, int finish) {
        return known.computeIfAbsent(new Key(piece.model(), piece.turns(), north, finish), key -> {
            float aside = Finishes.shift(finish) - 0.5F;
            return host.model(key.model, key.turns * 90, north ? 0 : aside, north ? aside : 0, 0, 1);
        });
    }
}
