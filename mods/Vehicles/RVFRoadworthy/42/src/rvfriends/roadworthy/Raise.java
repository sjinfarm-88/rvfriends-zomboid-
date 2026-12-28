package rvfriends.roadworthy;

import java.util.Collections;
import java.util.Map;
import java.util.WeakHashMap;
import zombie.core.skinnedmodel.model.ModelSlotRenderData;
import zombie.vehicles.BaseVehicle;

/** Vehicles drawn higher than they stand. What they weigh on and bump into stays on the ground. */
public final class Raise {
    private static final Map<BaseVehicle, Float> HEIGHTS = Collections.synchronizedMap(new WeakHashMap<>());
    private static volatile boolean any;

    static void set(BaseVehicle vehicle, float height) {
        if (height > 0f) HEIGHTS.put(vehicle, height);
        else HEIGHTS.remove(vehicle);
        any = !HEIGHTS.isEmpty();
    }

    public static void drawn(ModelSlotRenderData data) {
        if (!any || !(data.object instanceof BaseVehicle vehicle) || BaseVehicle.renderToTexture) return;
        Float height = HEIGHTS.get(vehicle);
        if (height != null) data.centerOfMassY += height;
    }

    private Raise() {}
}
