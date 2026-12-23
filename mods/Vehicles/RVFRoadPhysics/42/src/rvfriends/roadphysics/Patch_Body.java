package rvfriends.roadphysics;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.characters.IsoGameCharacter;
import zombie.vehicles.BaseVehicle;

@Patch(className = "zombie.vehicles.BaseVehicle", methodName = "calculateDamageWithCharacter")
public class Patch_Body {
    @Patch.OnExit
    public static void exit(@Patch.This BaseVehicle self, @Patch.Argument(0) IsoGameCharacter hit, @Patch.Return(readOnly = false) int damage) {
        damage = Road.pastGuard(self, hit, damage);
    }
}
