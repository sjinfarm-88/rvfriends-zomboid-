package rvfriends.roadphysics;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.vehicles.BaseVehicle;

@Patch(className = "zombie.vehicles.BaseVehicle", methodName = "crash")
public class Patch_Crash {
    @Patch.OnEnter(skipOn = true)
    public static boolean enter(@Patch.This BaseVehicle self) {
        return Road.reports(self);
    }
}
