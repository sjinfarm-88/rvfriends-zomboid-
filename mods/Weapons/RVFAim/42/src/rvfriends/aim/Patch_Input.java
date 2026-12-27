package rvfriends.aim;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.characters.component.CharacterInputComponent;

@Patch(className = "zombie.characters.component.CharacterInputComponent", methodName = "frameStep")
public class Patch_Input {
    @Patch.OnExit
    public static void exit(@Patch.This CharacterInputComponent input) {
        Aim.input(input);
    }
}
