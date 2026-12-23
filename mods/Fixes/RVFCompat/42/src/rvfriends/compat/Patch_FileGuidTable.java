package rvfriends.compat;

import me.zed_0xff.zombie_buddy.Patch;

/** Keeps fileGuidTable paths written as "./" plus a plain relative path (PatchBundle's), which 42.23 drops: the game's own check runs on them without the "./". */
@Patch(className = "zombie.FileGuidTable", methodName = "dropEntriesWithUnsafePaths")
public class Patch_FileGuidTable {
    @Patch.OnEnter
    public static void enter(@Patch.This Object table) {
        GuidPaths.hideDotSlash(table);
    }

    @Patch.OnExit
    public static void exit() {
        GuidPaths.restoreDotSlash();
    }
}
