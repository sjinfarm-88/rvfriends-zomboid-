package rvfriends.drivingview;

import org.joml.Matrix4f;
import org.joml.Vector3f;

import me.zed_0xff.zombie_buddy.Patch;

/** The parameter types pick the one "bounds" that is given a model's matrix and its mesh's corners. */
@Patch(className = "viewpoint.render.ModelDraws", methodName = "bounds")
public class Patch_ModelPlaced {
    @Patch.OnEnter
    public static void enter(@Patch.Argument(1) Matrix4f placed, @Patch.Argument(2) Vector3f meshLow,
            @Patch.Argument(3) Vector3f meshHigh) {
        DrivingView.modelPlaced(placed, meshLow, meshHigh);
    }
}
