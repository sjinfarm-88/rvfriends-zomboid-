package rvfriends.aim;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.characters.IsoGameCharacter;

@Patch(className = "viewpoint.camera.Impulses", methodName = "shot")
public class Patch_Shot {
    @Patch.OnEnter(skipOn = true)
    public static boolean enter(@Patch.Argument(0) IsoGameCharacter shooter) {
        return Aim.kickedByUs(shooter);
    }
}
