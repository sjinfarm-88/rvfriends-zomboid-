package rvfriends.aim;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "viewpoint.gunplay.ShotDebug", methodName = "shot")
public class Patch_ShotWay {
    @Patch.OnEnter
    public static void enter(@Patch.Argument(0) double east, @Patch.Argument(1) double south, @Patch.Argument(2) double up) {
        Aim.shotWentTo(east, south, up);
    }
}
