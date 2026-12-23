package rvfriends.recoil;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "viewpoint.input.Look", methodName = "readBeforeDrawing")
public class Patch_Frame {
    @Patch.OnEnter
    public static void enter() {
        SteadyRecoil.beforeLookIsRead();
    }
}
