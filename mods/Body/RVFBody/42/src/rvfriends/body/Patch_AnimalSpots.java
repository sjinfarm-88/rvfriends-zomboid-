package rvfriends.body;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.characters.animals.behavior.BaseAnimalBehavior;
import zombie.iso.IsoMovingObject;

@Patch(className = "zombie.characters.animals.behavior.BaseAnimalBehavior", methodName = "spotted")
public class Patch_AnimalSpots {
    @Patch.OnEnter
    public static void enter(@Patch.This BaseAnimalBehavior self, @Patch.Argument(0) IsoMovingObject other,
        @Patch.Argument(value = 2, readOnly = false) float distance) {
        distance = AnimalCalm.seems(self, other, distance);
    }
}
