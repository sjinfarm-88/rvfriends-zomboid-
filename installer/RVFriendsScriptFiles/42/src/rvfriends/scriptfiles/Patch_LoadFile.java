package rvfriends.scriptfiles;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.scripting.ScriptLoadMode;

@Patch(className = "zombie.scripting.ScriptManager", methodName = "LoadFile")
public class Patch_LoadFile {
    @Patch.OnExit
    public static void exit(@Patch.Argument(0) ScriptLoadMode loadMode, @Patch.Argument(1) String fileName) {
        HiddenFiles.afterFile(loadMode, fileName);
    }
}
