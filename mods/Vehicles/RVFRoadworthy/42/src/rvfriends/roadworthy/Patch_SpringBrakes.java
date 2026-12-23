package rvfriends.roadworthy;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.physics.CarController;

@Patch(className = "zombie.core.physics.CarController", methodName = "update")
public class Patch_SpringBrakes {
    @Patch.OnExit
    public static void exit(@Patch.This CarController self) {
        Brakes.limited(self);
        Brakes.driven(self);
    }
}
