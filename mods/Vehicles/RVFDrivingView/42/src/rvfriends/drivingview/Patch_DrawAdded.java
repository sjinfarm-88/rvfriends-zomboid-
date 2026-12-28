package rvfriends.drivingview;

import org.joml.Matrix4f;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "viewpoint.render.ModelDraws", methodName = "add")
public class Patch_DrawAdded {
    @Patch.OnEnter
    public static void enter(@Patch.This Object draws, @Patch.Argument(3) Matrix4f placed,
            @Patch.Argument(value = 7, readOnly = false) int flags) {
        flags = DrivingView.drawAdded(draws, placed, flags);
    }
}
