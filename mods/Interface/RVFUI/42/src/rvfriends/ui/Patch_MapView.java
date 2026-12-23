package rvfriends.ui;

import me.zed_0xff.zombie_buddy.Patch;
import org.joml.Matrix4f;
import zombie.worldMap.WorldMapRenderer;

@Patch(className = "zombie.worldMap.WorldMapRenderer", methodName = "calcMatrices")
public class Patch_MapView {
    @Patch.OnExit
    public static void exit(@Patch.This WorldMapRenderer renderer, @Patch.Argument(4) Matrix4f modelView) {
        MapView.apply(renderer, modelView);
    }
}
