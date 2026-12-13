package rvfriends.recoil;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.characters.IsoGameCharacter;

@Patch(className = "zombie.EffectsManager", methodName = "startMuzzleFlash")
public class Patch_Shot {
    @Patch.OnEnter
    public static void enter(@Patch.Argument(0) IsoGameCharacter shooter) {
        SteadyRecoil.shot(shooter);
    }
}
