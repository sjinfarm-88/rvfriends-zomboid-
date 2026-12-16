package rvfriends.compat;

import me.zed_0xff.zombie_buddy.Patch;

@Patch(className = "zombie.ZomboidFileSystem", methodName = "loadMod")
public class Patch_LoadMod {
    @Patch.OnEnter
    public static void enter() {
        VersionCaps.beforeFirstModLoads();
    }
}
