package rvfriends.roofeaves;

import viewpoint.world.RoofPiece;
import zombie.core.properties.PropertyContainer;
import zombie.iso.IsoDirections;
import zombie.iso.SpriteDetails.IsoFlagType;

/** The two sides of a building that the game's own view never shows. */
enum Side {
    WEST(RoofPiece.W, RoofPiece.E, "roofs_accents_01_18", IsoDirections.W, IsoFlagType.WallW, IsoFlagType.WindowW, IsoFlagType.DoorWallW),
    NORTH(RoofPiece.N, RoofPiece.S, "roofs_accents_01_17", IsoDirections.N, IsoFlagType.WallN, IsoFlagType.WindowN, IsoFlagType.DoorWallN);

    final String board;
    final IsoDirections direction;
    final byte opposite;
    private final byte facing;
    private final IsoFlagType[] walls;

    Side(byte facing, byte opposite, String board, IsoDirections direction, IsoFlagType... walls) {
        this.facing = facing;
        this.opposite = opposite;
        this.board = board;
        this.direction = direction;
        this.walls = walls;
    }

    boolean slopesTo(RoofPiece piece) {
        boolean slope = piece.kind == RoofPiece.SLOPE || piece.kind == RoofPiece.HIP;
        return slope && (piece.facing == facing || piece.other == facing);
    }

    boolean hasWall(PropertyContainer tile) {
        if (tile.has(IsoFlagType.WallNW)) return true;
        for (IsoFlagType wall : walls) if (tile.has(wall)) return true;
        return false;
    }

    /** Distances from the middle of the square towards this side; its edge is at 0.5. */
    float reach(Box box) {
        return this == WEST ? -box.west() : -box.north();
    }

    float back(Box box) {
        return this == WEST ? -box.east() : -box.south();
    }

    float length(Box box) {
        return this == WEST ? box.south() - box.north() : box.east() - box.west();
    }
}
