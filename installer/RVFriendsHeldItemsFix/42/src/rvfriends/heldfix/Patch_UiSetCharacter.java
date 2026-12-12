package rvfriends.heldfix;

import me.zed_0xff.zombie_buddy.Patch;

/** Notes which AnimatedModels belong to a UI 3D model (the inventory character), so corpses and other models are never touched. */
@Patch(className = "zombie.ui.UI3DModel", methodName = "setCharacter")
public class Patch_UiSetCharacter {
    @Patch.OnEnter
    public static void enter(@Patch.This Object self) {
        HeldItems.uiModel(self);
    }
}
