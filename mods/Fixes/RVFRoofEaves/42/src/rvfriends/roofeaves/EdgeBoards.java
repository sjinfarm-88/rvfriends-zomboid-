package rvfriends.roofeaves;

import java.lang.invoke.MethodHandle;
import java.lang.invoke.MethodHandles;
import java.lang.reflect.Method;
import java.util.List;

import viewpoint.world.RoofPiece;
import viewpoint.world.RoofPieces;
import zombie.iso.IsoGridSquare;
import zombie.iso.IsoObject;
import zombie.iso.sprite.IsoSprite;
import zombie.iso.sprite.IsoSpriteManager;

/** Closes the gap under the low edge of a west or north roof with the game's own edge board. */
public final class EdgeBoards {
    private static final Side[] SIDES = Side.values();
    /** Gaps in squares. Lower ones hide behind the wall; higher ones are other faults of the map, not a missing board. */
    private static final float LOWEST_GAP = 0.3f, HIGHEST_GAP = 0.7f;
    /** Where the game's own boards sit on the front of a roof: this far outside the edge, and this far above the roof's low side. */
    private static final float OUTSIDE = 0.56f, ABOVE = 0.08f;

    private static MethodHandle draw;
    private static volatile boolean off;
    private static boolean said;

    public static void under(IsoObject roof, IsoSprite sprite, float x, float y, float height, int square) {
        if (off || sprite == null) return;
        try {
            RoofPiece piece = RoofPieces.of(sprite.getName());
            if (piece == null || !piece.unseen()) return;
            Box box = Box.of(sprite);
            if (box == null || box.bottom() < LOWEST_GAP || box.bottom() > HIGHEST_GAP) return;
            for (Side side : SIDES) {
                if (side.slopesTo(piece) && isOpen(roof.getSquare(), side, box.bottom())) board(side, box.bottom(), x, y, height, square);
            }
        } catch (Throwable t) {
            off = true;
            System.out.println(Main.TAG + "switched off, roofs stay as Viewpoint draws them: " + t);
        }
    }

    private static boolean isOpen(IsoGridSquare square, Side side, float gap) {
        if (square == null) return false;
        for (IsoObject object : square.getObjects()) {
            if (closes(object.getSprite(), side, gap)) return false;
        }
        IsoGridSquare next = square.getAdjacentSquare(side.direction);
        return next == null || !hasRoof(next.getObjects());
    }

    private static boolean closes(IsoSprite sprite, Side side, float gap) {
        if (sprite == null) return false;
        if (side.hasWall(sprite.getProperties())) return true;
        Box box = Box.of(sprite);
        return box != null && side.back(box) > 0.3f && side.length(box) > 0.8f && box.bottom() < 0.1f && box.top() > gap - 0.1f;
    }

    private static boolean hasRoof(List<IsoObject> objects) {
        for (IsoObject object : objects) {
            RoofPiece piece = object.getSprite() == null ? null : RoofPieces.of(object.getSprite().getName());
            if (piece != null && piece.kind != RoofPiece.EAVE) return true;
        }
        return false;
    }

    /** One board is about half a square high, so a taller gap gets a second one behind the first. */
    private static void board(Side side, float gap, float x, float y, float height, int square) throws Throwable {
        IsoSprite board = IsoSpriteManager.instance.namedMap.get(side.board);
        if (board == null) return;
        Box box = Box.of(board);
        float out = box == null ? 0f : OUTSIDE - side.reach(box);
        float up = box == null ? 0f : gap + ABOVE - box.top();
        draw(board, x + side.direction.dx() * out, y + side.direction.dy() * out, height + up, square);
        if (box != null && box.bottom() + up > 0.05f) draw(board, x + side.direction.dx() * (out - 0.01f), y + side.direction.dy() * (out - 0.01f), height, square);
        if (!said) System.out.println(Main.TAG + "closing the gaps under west and north roof edges in Viewpoint");
        said = true;
    }

    /** Viewpoint also waits for the board's model here, and gathers the square again once it is read. */
    private static void draw(IsoSprite board, float x, float y, float height, int square) throws Throwable {
        if (draw == null) {
            Method part = Class.forName("viewpoint.world.PackGather", false, RoofPieces.class.getClassLoader())
                .getDeclaredMethod("part", IsoSprite.class, float.class, float.class, float.class, int.class);
            part.setAccessible(true);
            draw = MethodHandles.lookup().unreflect(part);
        }
        draw.invoke(board, x, y, height, square);
    }

    private EdgeBoards() {}
}
