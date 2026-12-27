package rvfriends.seatbelts;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.characters.IsoGameCharacter;

@Patch(className = "zombie.vehicles.BaseVehicle", methodName = "addRandomDamageFromCrash")
public class Patch_CrashInjury {
    @Patch.OnEnter
    public static void enter(@Patch.Argument(0) IsoGameCharacter person, @Patch.Argument(value = 1, readOnly = false) float damage) {
        damage = CrashInjury.afterBelt(person, damage);
    }
}
