package rvfriends.drivingview;

import me.zed_0xff.zombie_buddy.Patch;
import viewpoint.render.FrameContext;

@Patch(className = "viewpoint.render.AddonDraws", methodName = "last")
public class Patch_PictureDone {
    @Patch.OnEnter
    public static void enter(@Patch.Argument(0) FrameContext frame) {
        DrivingView.pictureDone(frame);
    }
}
