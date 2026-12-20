package rvfriends.compat;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "zombie.gameStates.ChooseGameInfo$Mod", methodName = "isAvailable")
public class Patch_ModAvailable {
    @Patch.OnExit
    public static void exit(@Patch.This Object mod, @Patch.Return(readOnly = false) boolean available) {
        available = VersionCaps.available(mod, available);
    }
}
