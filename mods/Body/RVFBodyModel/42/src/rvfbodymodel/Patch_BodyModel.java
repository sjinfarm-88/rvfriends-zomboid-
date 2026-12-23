package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.characters.IsoGameCharacter;
import zombie.core.skinnedmodel.model.Model;

@Patch(className = "zombie.core.skinnedmodel.ModelManager", methodName = "getBodyModel")
public class Patch_BodyModel {
    @Patch.OnExit
    public static void exit(@Patch.Argument(0) IsoGameCharacter chr, @Patch.Return(readOnly = false) Model model) {
        model = Bodies.bodyFor(chr, model);
    }
}
