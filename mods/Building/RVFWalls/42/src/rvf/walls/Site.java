package rvf.walls;

import rvf.walls.Material.Shape;
import rvf.walls.Plan.Lining;
import rvf.walls.Plan.Wall;
import zombie.core.properties.PropertyContainer;
import zombie.iso.IsoGridSquare;
import zombie.iso.IsoObject;
import zombie.iso.IsoWorld;
import zombie.iso.SpriteDetails.IsoFlagType;
import zombie.iso.areas.isoregion.regions.IWorldRegion;
import zombie.iso.areas.isoregion.regions.IsoWorldRegion;
import zombie.iso.objects.IsoThumpable;
import zombie.scripting.entity.GameEntityScript;

final class Site implements Plan.Map {
    private final int storey;

    Site(int storey) {
        this.storey = storey;
    }

    @Override
    public Wall at(int x, int y, boolean north) {
        IsoGridSquare square = square(x, y);
        if (square == null) {
            return null;
        }

        boolean other = false;
        for (int i = 0; i < square.getObjects().size(); i++) {
            IsoObject object = square.getObjects().get(i);
            Wall wall = object instanceof IsoThumpable thing && thing.getNorth() == north ? built(thing) : null;
            if (wall != null) {
                return wall;
            }

            other |= standsOn(object, north);
        }

        return other ? Plan.OTHER : null;
    }

    /** The wall a player built here, or null when the object is anything else. */
    Wall built(IsoThumpable thing) {
        GameEntityScript recipe = thing.getEntityScript();
        String sprite = thing.getSpriteName();
        Material material = Material.of(recipe == null ? null : recipe.getName(), sprite);
        IsoGridSquare own = thing.getSquare();
        if (material == null || own == null || thing.isCorner()) {
            return null;
        }

        int here = shelter(own);
        int there = shelter(across(thing));
        int finish = material.family().takesPlaster() ? Finishes.of(sprite) : 0;
        Lining lining = finish == 0 ? Lining.BARE : here == ROOM && there == ROOM ? Lining.BOTH_SIDES : Lining.ONE_SIDE;
        return new Wall(material, lining, finish, there > here);
    }

    private IsoGridSquare across(IsoThumpable thing) {
        IsoGridSquare own = thing.getSquare();
        return thing.getNorth() ? square(own.getX(), own.getY() - 1) : square(own.getX() - 1, own.getY());
    }

    /** Whether the outside of a wall or door is the square it stands on. */
    boolean flipped(IsoThumpable thing) {
        return shelter(across(thing)) > shelter(thing.getSquare());
    }

    private static final int OPEN = 0;
    private static final int YARD = 1;
    private static final int ROOM = 2;

    /** How much of an inside a square is. The plaster and the studs go to the side with more of it. */
    private static int shelter(IsoGridSquare square) {
        if (square == null) {
            return OPEN;
        }

        IWorldRegion region = square.getIsoWorldRegion();
        if (square.getRoomID() != -1L || region != null && region.isPlayerRoom()) {
            return ROOM;
        }

        return region instanceof IsoWorldRegion whole && whole.isEnclosed() ? YARD : OPEN;
    }

    /** Whether one of our walls ends at the north-west point of this square, so that it brings its own corner. */
    boolean cornerTaken(IsoGridSquare square) {
        int x = square.getX();
        int y = square.getY();
        return ours(at(x - 1, y, true)) || ours(at(x, y - 1, false));
    }

    private static boolean ours(Wall wall) {
        return wall != null && wall != Plan.OTHER;
    }

    /** Any other wall, window or door frame, by what its picture says. */
    private static boolean standsOn(IsoObject object, boolean north) {
        PropertyContainer is = object.getSprite() == null ? null : object.getSprite().getProperties();
        if (is == null) {
            return false;
        }

        return north
            ? is.has(IsoFlagType.WallN) || is.has(IsoFlagType.DoorWallN) || is.has(IsoFlagType.WindowN) || is.has(IsoFlagType.WallNW)
            : is.has(IsoFlagType.WallW) || is.has(IsoFlagType.DoorWallW) || is.has(IsoFlagType.WindowW) || is.has(IsoFlagType.WallNW);
    }

    private IsoGridSquare square(int x, int y) {
        return IsoWorld.instance.currentCell.getGridSquare(x, y, storey);
    }
}
