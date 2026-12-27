package rvflimbs;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.characters.IsoGameCharacter;
import zombie.core.skinnedmodel.ModelManager.ModelSlot;
import zombie.inventory.InventoryItem;
import zombie.scripting.objects.ItemReplacement;

@Patch(className = "zombie.core.skinnedmodel.ModelManager", methodName = "addEquippedModelInstance")
public class Patch_HeldLook {
    @Patch.OnEnter
    public static void enter(@Patch.Argument(0) IsoGameCharacter holder, @Patch.Argument(1) ModelSlot slot, @Patch.Argument(2) InventoryItem item,
                             @Patch.Argument(3) String boneName, @Patch.Argument(value = 4, readOnly = false) ItemReplacement look) {
        if (slot != null) look = Held.look(holder, slot.model, item, boneName, look);
    }
}
