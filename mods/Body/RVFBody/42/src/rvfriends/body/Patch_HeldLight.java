package rvfriends.body;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.characters.IsoGameCharacter;
import zombie.characters.IsoPlayer;
import zombie.inventory.InventoryItem;

@Patch(className = "zombie.characters.IsoGameCharacter$TorchInfo", methodName = "set")
public class Patch_HeldLight {
    @Patch.OnExit
    public static void exit(@Patch.This IsoGameCharacter.TorchInfo self, @Patch.Argument(0) IsoPlayer player,
        @Patch.Argument(1) InventoryItem item) {
        BladeLight.tint(self, item);
    }
}
