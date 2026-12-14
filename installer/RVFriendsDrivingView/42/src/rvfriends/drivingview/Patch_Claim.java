package rvfriends.drivingview;

import me.zed_0xff.zombie_buddy.Patch;
import viewpoint.core.CameraShot;

@Patch(className = "viewpoint.input.ClaimedCamera", methodName = "capture")
public class Patch_Claim {
    @Patch.OnExit
    public static void exit(@Patch.Argument(0) CameraShot shot, @Patch.Return(readOnly = false) float fieldOfView) {
        fieldOfView = DrivingView.claim(shot, fieldOfView);
    }
}
