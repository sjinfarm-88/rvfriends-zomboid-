package rvflimbs;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.characters.IsoGameCharacter;

@Patch(className = "zombie.core.skinnedmodel.ModelManager", methodName = "DoCharacterModelEquipped")
public class Patch_LetGo {
    @Patch.OnEnter
    public static void enter(@Patch.Argument(0) IsoGameCharacter holder) {
        Held.letGo(holder);
    }
}
