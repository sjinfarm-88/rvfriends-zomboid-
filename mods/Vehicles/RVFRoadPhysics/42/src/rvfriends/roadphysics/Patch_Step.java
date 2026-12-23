package rvfriends.roadphysics;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "zombie.core.physics.WorldSimulation", methodName = "updateVehiclePhysics")
public class Patch_Step {
    @Patch.OnExit
    public static void exit() {
        Road.step();
    }
}
