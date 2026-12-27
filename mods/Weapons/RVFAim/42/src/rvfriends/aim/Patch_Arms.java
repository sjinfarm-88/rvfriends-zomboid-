package rvfriends.aim;

import me.zed_0xff.zombie_buddy.Patch;
import viewpoint.render.ModelDraws;

@Patch(className = "viewpoint.render.ArmsTurn", methodName = "turn", strictMatch = true)
public class Patch_Arms {
    @Patch.OnExit
    public static void exit(@Patch.Argument(0) ModelDraws source, @Patch.Argument(1) ModelDraws drawn,
            @Patch.Argument(2) float facing, @Patch.Argument(3) float yaw, @Patch.Argument(4) float pitch) {
        Aim.armsTurned(source, drawn);
    }
}
