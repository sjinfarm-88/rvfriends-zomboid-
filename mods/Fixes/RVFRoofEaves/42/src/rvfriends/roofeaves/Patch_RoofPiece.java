package rvfriends.roofeaves;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.iso.IsoObject;
import zombie.iso.sprite.IsoSprite;

/** Runs after Viewpoint has added one object of a square to the picture. */
@Patch(className = "viewpoint.world.PackGather", methodName = "object")
public class Patch_RoofPiece {
    @Patch.OnExit
    public static void exit(@Patch.Argument(0) IsoObject object, @Patch.Argument(1) IsoSprite sprite, @Patch.Argument(2) float x,
                            @Patch.Argument(3) float y, @Patch.Argument(4) float height, @Patch.Argument(5) int square, @Patch.Return boolean drawn) {
        if (drawn) EdgeBoards.under(object, sprite, x, y, height, square);
    }
}
