package rvfriends.roadworthy;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.physics.CarController;

@Patch(className = "zombie.core.physics.CarController", methodName = "control_Braking")
public class Patch_BrakePedal {
    @Patch.OnExit
    public static void exit(@Patch.This CarController self) {
        Brakes.pedalPressed(self);
    }
}
