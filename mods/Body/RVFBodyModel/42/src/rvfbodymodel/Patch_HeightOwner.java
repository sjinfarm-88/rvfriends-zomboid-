package rvfbodymodel;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.characters.IsoGameCharacter;
import zombie.core.skinnedmodel.animation.AnimationPlayer;

@Patch(className = "zombie.core.skinnedmodel.animation.AnimationPlayer", methodName = "updateForwardDirection")
public class Patch_HeightOwner {
    @Patch.OnEnter
    public static void enter(@Patch.This AnimationPlayer skeleton, @Patch.Argument(0) IsoGameCharacter chr) {
        Heights.note(skeleton, chr);
        Swinging.note(skeleton, chr);
    }
}
