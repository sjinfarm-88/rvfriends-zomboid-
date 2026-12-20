package rvfriends.drivingview;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "viewpoint.game.Hearing", methodName = "listen")
public class Patch_Hearing {
    @Patch.OnEnter
    public static void enter() {
        DrivingView.hearing(true);
    }

    @Patch.OnExit
    public static void exit() {
        DrivingView.hearing(false);
    }
}
