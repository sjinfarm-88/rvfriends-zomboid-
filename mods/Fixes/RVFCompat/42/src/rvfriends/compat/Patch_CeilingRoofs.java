package rvfriends.compat;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "ceilinglights.Roofs", methodName = "over")
public class Patch_CeilingRoofs {
    @Patch.OnEnter(skipOn = true)
    public static boolean enter(@Patch.Argument(2) int ceilingLevel) {
        return CeilingRoofs.noneAbove(ceilingLevel);
    }
}
