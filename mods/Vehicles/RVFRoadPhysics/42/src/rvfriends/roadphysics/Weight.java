package rvfriends.roadphysics;

import java.util.List;
import zombie.scripting.ScriptManager;
import zombie.scripting.objects.Item;
import zombie.vehicles.BaseVehicle;
import zombie.vehicles.VehiclePart;

/** Gives a vehicle the weight of the real one. The game adds the parts and the cargo on top, so the parts a whole car has come off first. */
final class Weight {
    static void set(BaseVehicle vehicle, float kg) {
        if (kg <= 0f) return;
        float body = Math.max(kg * 0.5f, kg - wholeParts(vehicle));
        if (Math.abs(vehicle.getInitialMass() - body) < 1f) return;
        vehicle.setInitialMass(body);
        vehicle.updateTotalMass();
    }

    private static float wholeParts(BaseVehicle vehicle) {
        float sum = 0f;
        for (int i = 0; i < vehicle.getPartCount(); i++) {
            VehiclePart part = vehicle.getPartByIndex(i);
            List<String> types = part.getItemType();
            if (types == null || types.isEmpty()) continue;
            Item item = ScriptManager.instance.FindItem(types.get(0));
            if (item != null) sum += item.getActualWeight();
        }
        return sum;
    }

    private Weight() {}
}
