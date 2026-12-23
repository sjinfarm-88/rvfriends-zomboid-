package rvfriends.roadphysics;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "zombie.core.physics.WorldSimulation", methodName = "update")
public class Patch_Frame {
    @Patch.OnEnter
    public static void enter() {
        Road.frameBegins();
    }

    @Patch.OnExit
    public static void exit() {
        Road.frameEnds();
    }
}
