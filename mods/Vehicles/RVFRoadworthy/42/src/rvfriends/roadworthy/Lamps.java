package rvfriends.roadworthy;

import java.util.Collections;
import java.util.Map;
import java.util.WeakHashMap;
import viewpoint.light.LampFixture;
import zombie.iso.IsoLightSource;

/** Viewpoint hangs a lamp without a switch under the ceiling. Ours shine from where their heads are. */
public final class Lamps {
    private static final Map<IsoLightSource, float[]> PLACES = Collections.synchronizedMap(new WeakHashMap<>());

    static void put(IsoLightSource light, float x, float y, float rise) {
        PLACES.put(light, new float[] { x, y, rise });
    }

    public static LampFixture fixture(IsoLightSource light, LampFixture fixture) {
        float[] place = PLACES.get(light);
        return place == null ? fixture : new LampFixture(place[0], place[1], place[2]);
    }

    private Lamps() {}
}
