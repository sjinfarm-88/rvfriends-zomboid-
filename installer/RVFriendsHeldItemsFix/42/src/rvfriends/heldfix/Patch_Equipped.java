package rvfriends.heldfix;

import me.zed_0xff.zombie_buddy.Patch;

/**
 * AnimatedModel.DoCharacterModelEquipped draws the held items of a UI model from the model names it was given, without
 * the model script's scale and hold point, and never the game's held-bag (ReplaceInPrimaryHand / ReplaceInSecondHand)
 * models. For the inventory character only, the hands are drawn here the way ModelManager.addEquippedModelInstance
 * draws them in the world, and the method's own hand step is skipped for those hands (the names are put back after).
 * Belt, holster and back items are left to the method.
 */
@Patch(className = "zombie.core.skinnedmodel.advancedanimation.AnimatedModel", methodName = "DoCharacterModelEquipped")
public class Patch_Equipped {
    @Patch.OnEnter
    public static void enter(@Patch.This Object self) {
        HeldItems.before(self);
    }

    @Patch.OnExit
    public static void exit(@Patch.This Object self) {
        HeldItems.after(self);
    }
}
