package rvfriends.radial;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "org.lwjglx.input.Keyboard", methodName = "addCharEvent")
public class Patch_TypedLetter {
    @Patch.OnEnter
    public static void enter(@Patch.Argument(value = 0, readOnly = false) char letter) {
        letter = TypedLetters.typed(letter);
    }
}
