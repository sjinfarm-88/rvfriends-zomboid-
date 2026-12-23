package rvfriends.drivingview;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "viewpoint.input.SeatedEye", methodName = "offset")
public class Patch_SeatHeight {
    @Patch.OnExit
    public static void exit(@Patch.Argument(0) String vehicle, @Patch.Return(readOnly = false) float height) {
        height = DrivingView.seatHeight(vehicle, height);
    }
}
