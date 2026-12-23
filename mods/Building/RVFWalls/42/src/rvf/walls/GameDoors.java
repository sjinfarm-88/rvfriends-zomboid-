package rvf.walls;

import java.util.HashMap;
import java.util.Map;
import java.util.function.Consumer;
import zombie.iso.IsoChunk;
import zombie.iso.IsoGridSquare;
import zombie.iso.IsoObject;
import zombie.iso.IsoWorld;
import zombie.iso.SpriteModel;
import zombie.iso.objects.IsoThumpable;
import zombie.iso.sprite.IsoSprite;
import zombie.iso.sprite.IsoSpriteManager;

/** The game's own swinging doors. Viewpoint prefers them to an add-on's up close, so they are put away while ours are shown. */
final class GameDoors {
    private final Map<IsoSprite, SpriteModel> away = new HashMap<>();

    /** Every world makes its sprites anew, so this is asked every frame. */
    void putAway(Consumer<IsoObject> redraw) {
        boolean found = false;
        for (String name : Door.sprites()) {
            IsoSprite sprite = IsoSpriteManager.instance.getNamedMap().get(name);
            if (sprite != null && sprite.spriteModel != null) {
                away.put(sprite, sprite.spriteModel);
                sprite.spriteModel = null;
                found = true;
            }
        }

        if (found && IsoWorld.instance.currentCell != null) {
            redrawLoaded(redraw);
        }
    }

    void bringBack() {
        away.forEach((sprite, model) -> sprite.spriteModel = model);
        away.clear();
    }

    private static void redrawLoaded(Consumer<IsoObject> redraw) {
        for (IsoChunk chunk : IsoWorld.instance.currentCell.getChunkMap(0).getChunks()) {
            if (chunk == null) {
                continue;
            }

            for (IsoGridSquare[] level : chunk.squares) {
                for (IsoGridSquare square : level) {
                    redrawDoors(square, redraw);
                }
            }
        }
    }

    private static void redrawDoors(IsoGridSquare square, Consumer<IsoObject> redraw) {
        for (int i = square == null ? 0 : square.getObjects().size(); i > 0; i--) {
            if (square.getObjects().get(i - 1) instanceof IsoThumpable thing && thing.isDoor()) {
                redraw.accept(thing);
            }
        }
    }
}
