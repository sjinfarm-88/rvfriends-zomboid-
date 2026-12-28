package rvflimbs;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.core.skinnedmodel.model.ModelInstance;
import zombie.scripting.objects.ModelAttachment;

@Patch(className = "zombie.core.skinnedmodel.model.ModelInstance", methodName = "getAttachmentById")
public class Patch_HeldByRightEntry {
    @Patch.OnExit
    public static void exit(@Patch.This ModelInstance model, @Patch.Argument(0) Object id, @Patch.Return(readOnly = false) ModelAttachment entry) {
        entry = Held.entry(model, id, entry);
    }
}
