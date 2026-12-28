package rvfriends.drivingview;

import org.joml.Matrix4f;

import viewpoint.render.ModelDraws;
import zombie.characters.IsoGameCharacter;
import zombie.vehicles.BaseVehicle;

/** Forced by Viewpoint: whoever sits in a vehicle, and whatever lies in it, is added apart from the vehicle, some of it
 *  by other mods. A draw with SHADOW and without COLOUR is how it draws your own hat in first person. */
final class Draws {
    private enum Goes { BY_ITS_PLACE, BY_THE_FIRST_PLACE, STAYS, LEFT_OUT, LEFT_OUT_AS_GLASS }

    private static final float HIGHER_THAN_THE_ROAD = 0.3f, FAR_BELOW = 20f;

    private static Object picture;
    private static Box[] leftOut = Towed.NOTHING;
    private static Goes next = Goes.BY_ITS_PLACE;

    static void frameBegins(Object drawsOfTheFrame, Box[] leftOutOfIt) {
        picture = drawsOfTheFrame;
        leftOut = leftOutOfIt;
        ofNobody();
    }

    static void of(BaseVehicle vehicle) {
        next = isLeftOut(vehicle) ? Goes.LEFT_OUT_AS_GLASS : Goes.STAYS;
    }

    static void of(IsoGameCharacter person) {
        BaseVehicle sitsIn = person.getVehicle();
        if (sitsIn == null) next = Goes.BY_THE_FIRST_PLACE;
        else next = isLeftOut(sitsIn) ? Goes.LEFT_OUT : Goes.STAYS;
    }

    static void ofNobody() {
        next = Goes.BY_ITS_PLACE;
    }

    static int flags(Object addedTo, Matrix4f placed, int viewpointsOwn) {
        if (leftOut.length == 0 || addedTo != picture || next == Goes.STAYS) return viewpointsOwn;
        if (next == Goes.LEFT_OUT_AS_GLASS) return viewpointsOwn & ~ModelDraws.COLOUR | Glass.MARK;
        boolean goes = next == Goes.LEFT_OUT || standsInWhatIsLeftOut(placed.m30(), placed.m31(), placed.m32());
        if (next == Goes.BY_THE_FIRST_PLACE) next = goes ? Goes.LEFT_OUT : Goes.STAYS;
        return goes ? viewpointsOwn & ~ModelDraws.COLOUR : viewpointsOwn;
    }

    private static boolean isLeftOut(BaseVehicle vehicle) {
        for (Box box : leftOut) if (box.vehicle == vehicle.getId()) return true;
        return false;
    }

    private static boolean standsInWhatIsLeftOut(float x, float y, float z) {
        for (Box box : leftOut) {
            if (box.distanceOutside(x, y, z) == 0f && box.lengthInside(x, y, z, x, y - FAR_BELOW, z) > HIGHER_THAN_THE_ROAD)
                return true;
        }
        return false;
    }

    private Draws() {}
}
