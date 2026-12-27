package rvfriends.roofeaves;

import java.util.List;

import viewpoint.world.RoofPiece;
import viewpoint.world.RoofPieces;
import zombie.iso.IsoGridSquare;
import zombie.iso.IsoGridSquare.GetSquare;
import zombie.iso.IsoObject;
import zombie.iso.sprite.IsoSprite;
import zombie.iso.sprite.IsoSpriteManager;

/** Closes the gap under the low edge of a west or north roof with the game's own edge board. */
public final class EdgeBoards {
    private static final Side[] SIDES = Side.values();
    /** Gaps in squares. The bottom row of a roof rests on its wall and has none. */
    private static final float LOWEST_GAP = 0.15f, HIGHEST_GAP = 0.7f, HIGHEST_GAP_OVER_A_WALL = 0.9f;
    private static final float TOP_MEETS_EDGE = 0.15f;
    private static final float BOARD_FROM_MIDDLE = 0.56f, BOARD_ABOVE_LOW_EDGE = 0.08f;

    private static GetSquare map = IsoGridSquare.cellGetSquare;
    private static volatile boolean off;
    private static boolean said;

    public static void under(IsoObject roof, IsoSprite sprite, float x, float y, float height, int square) {
        if (off || sprite == null) return;
        try {
            RoofPiece piece = RoofPieces.of(sprite.getName());
            if (piece == null || !piece.unseen()) return;
            Box box = Box.of(sprite);
            if (box == null || box.bottom() < LOWEST_GAP) return;
            Spot spot = new Spot(x, y, height, square);
            for (Side side : SIDES) {
                if (side.slopesTo(piece) && isOpen(roof.getSquare(), side, box.bottom())) close(roof.getSquare(), side, piece, box.bottom(), spot);
            }
        } catch (Throwable t) {
            off = true;
            System.out.println(Main.TAG + "switched off, roofs stay as Viewpoint draws them: " + t);
        }
    }

    /** A higher gap is a missing board only where a wall ends under it, and a missing piece of roof where the wall stands further out. */
    private static void close(IsoGridSquare square, Side side, RoofPiece piece, float gap, Spot spot) throws Throwable {
        if (gap <= HIGHEST_GAP) {
            board(side, gap, spot);
        } else if (piece.kind == RoofPiece.SLOPE) {
            if (gap <= HIGHEST_GAP_OVER_A_WALL && hasWallBelow(square, side, 0)) board(side, gap, spot);
            else SteepRoof.goOn(square, side, gap, spot);
        }
    }

    private static boolean isOpen(IsoGridSquare square, Side side, float gap) throws Throwable {
        if (square == null) return false;
        for (IsoObject object : square.getObjects()) {
            if (closes(object.getSprite(), side, gap)) return false;
        }
        IsoGridSquare next = square.getAdjacentSquare(side.direction);
        return next == null || !roofGoesOn(next.getObjects(), gap);
    }

    private static boolean closes(IsoSprite sprite, Side side, float gap) {
        if (sprite == null) return false;
        if (side.hasWall(sprite.getProperties())) return true;
        Box box = Box.of(sprite);
        return box != null && side.back(box) > 0.3f && side.length(box) > 0.8f && box.bottom() < 0.1f && box.top() > gap - 0.1f;
    }

    /** The flat roof of a porch or a cellar entrance lies below the gap and hides nothing. */
    private static boolean roofGoesOn(List<IsoObject> next, float gap) throws Throwable {
        for (IsoObject object : next) {
            IsoSprite sprite = object.getSprite();
            if (sprite == null) continue;
            RoofPiece piece = RoofPieces.of(sprite.getName());
            if (piece != null ? piece.planar() : isSlopeAddedByViewpointRoofs(Picture.boxOnceRead(sprite), gap)) return true;
        }
        return false;
    }

    private static boolean isSlopeAddedByViewpointRoofs(Box box, float gap) {
        return box != null && box.fillsItsSquare() && Math.abs(box.top() - gap) < TOP_MEETS_EDGE;
    }

    static boolean hasWallBelow(IsoGridSquare square, Side side, int stepsOut) {
        IsoGridSquare below = map.getGridSquare(square.x + side.direction.dx() * stepsOut, square.y + side.direction.dy() * stepsOut, square.z - 1);
        if (below == null) return false;
        for (IsoObject object : below.getObjects()) {
            if (object.getSprite() != null && side.hasWall(object.getSprite().getProperties())) return true;
        }
        return false;
    }

    private static void board(Side side, float gap, Spot spot) throws Throwable {
        IsoSprite board = IsoSpriteManager.instance.namedMap.get(side.board);
        if (board == null) return;
        Box box = Box.of(board);
        float out = box == null ? 0f : BOARD_FROM_MIDDLE - side.reach(box);
        float up = box == null ? 0f : gap + BOARD_ABOVE_LOW_EDGE - box.top();
        Picture.add(board, spot.moved(side, out, up));
        boolean leavesGapBelow = box != null && box.bottom() + up > 0.05f;
        if (leavesGapBelow) Picture.add(board, spot.moved(side, out - 0.01f, 0f));
        if (!said) System.out.println(Main.TAG + "closing the gaps under west and north roof edges in Viewpoint");
        said = true;
    }

    private EdgeBoards() {}
}
