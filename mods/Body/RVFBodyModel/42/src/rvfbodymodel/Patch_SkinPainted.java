package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.asset.FileTask_LoadImageData;

@Patch(className = "zombie.asset.FileTask_LoadImageData", methodName = "call")
public class Patch_SkinPainted {
    @Patch.OnExit
    public static void exit(@Patch.This FileTask_LoadImageData task, @Patch.Return(readOnly = false) Object picture) {
        picture = HairPicture.whole(task.getErrorMessage(), Tones.painted(task.getErrorMessage(), picture));
    }
}
