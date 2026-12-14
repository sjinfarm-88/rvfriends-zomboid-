package rvfriends.drivingview;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.vehicles.BaseVehicle;

@Patch(className = "viewpoint.models.VehicleCapture", methodName = "capture")
public class Patch_VehicleDrawn {
    @Patch.OnEnter
    public static void enter(@Patch.Argument(2) BaseVehicle vehicle) {
        DrivingView.vehicleBegins(vehicle);
    }

    @Patch.OnExit
    public static void exit() {
        DrivingView.vehicleEnds();
    }
}
