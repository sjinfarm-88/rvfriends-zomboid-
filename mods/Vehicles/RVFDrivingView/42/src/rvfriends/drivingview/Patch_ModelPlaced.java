package rvfriends.drivingview;

import org.joml.Matrix4f;
import org.joml.Vector3f;

import me.zed_0xff.zombie_buddy.Patch;

/** Forced by Viewpoint: it has two methods named bounds, and only the one with these parameters gets a model's matrix. */
@Patch(className = "viewpoint.render.ModelDraws", methodName = "bounds")
public class Patch_ModelPlaced {
    @Patch.OnEnter
    public static void enter(@Patch.Argument(1) Matrix4f placed, @Patch.Argument(2) Vector3f meshLow,
            @Patch.Argument(3) Vector3f meshHigh) {
        DrivingView.modelPlaced(placed, meshLow, meshHigh);
    }
}
