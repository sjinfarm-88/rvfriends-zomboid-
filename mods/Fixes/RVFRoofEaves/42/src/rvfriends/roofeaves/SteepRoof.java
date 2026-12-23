package rvfriends.roofeaves;

import viewpoint.world.RoofPiece;
import viewpoint.world.RoofPieces;
import zombie.iso.IsoGridSquare;
import zombie.iso.IsoObject;
import zombie.iso.sprite.IsoSprite;

/** Barn roofs get steeper near the walls, but the game has steep tiles for the south and east only. This turns those round for the other sides. */
final class SteepRoof {
    private static final int ROWS_PER_STOREY = 3, WIDEST_ROOF = 14;
    private static final float ROW_HEIGHT = 2.4494896f / ROWS_PER_STOREY;

    static void goOn(IsoGridSquare edge, Side side, float gap, Spot spot) throws Throwable {
        int rows = Math.round(gap / ROW_HEIGHT);
        if (rows < 1 || rows > ROWS_PER_STOREY || Math.abs(gap - rows * ROW_HEIGHT) > 0.05f || !EdgeBoards.hasWallBelow(edge, side, rows)) return;
        IsoSprite[] tiles = farSide(edge, side, rows);
        if (tiles == null) return;
        for (int row = 0; row < rows; row++) Picture.addTurnedRound(tiles[row], spot.moved(side, rows - row, 0f));
    }

    /** Lowest first; null when the far side has no steep tiles. */
    private static IsoSprite[] farSide(IsoGridSquare edge, Side side, int rows) {
        IsoSprite[] tiles = new IsoSprite[rows];
        int found = 0;
        IsoGridSquare square = edge;
        for (int i = 0; i < WIDEST_ROOF && square != null && found < rows; i++) {
            for (IsoObject object : square.getObjects()) {
                IsoSprite tile = object.getSprite();
                RoofPiece piece = tile == null ? null : RoofPieces.of(tile.getName());
                boolean steep = piece != null && piece.kind == RoofPiece.SLOPE && piece.facing == side.opposite && piece.perStorey == ROWS_PER_STOREY;
                if (!steep || piece.step > rows || tiles[piece.step - 1] != null) continue;
                tiles[piece.step - 1] = tile;
                found++;
            }
            square = square.getAdjacentSquare(side.direction.Rot180());
        }
        return found == rows ? tiles : null;
    }

    private SteepRoof() {}
}
