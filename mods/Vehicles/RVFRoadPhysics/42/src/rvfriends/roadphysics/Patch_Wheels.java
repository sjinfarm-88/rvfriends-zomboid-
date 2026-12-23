package rvfriends.roadphysics;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.vehicles.BaseVehicle;

@Patch(className = "zombie.vehicles.BaseVehicle", methodName = "updateBulletStats")
public class Patch_Wheels {
    @Patch.OnEnter
    public static void enter(@Patch.This BaseVehicle self) {
        Road.wheelsBegin(self);
    }

    @Patch.OnExit
    public static void exit() {
        Road.wheelsEnd();
    }
}
