package rvfriends.roadworthy;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.model.ModelSlotRenderData;

@Patch(className = "zombie.core.skinnedmodel.model.ModelSlotRenderData", methodName = "init")
public class Patch_RaisedVehicle {
    @Patch.OnExit
    public static void exit(@Patch.This ModelSlotRenderData self) {
        Raise.drawn(self);
    }
}
