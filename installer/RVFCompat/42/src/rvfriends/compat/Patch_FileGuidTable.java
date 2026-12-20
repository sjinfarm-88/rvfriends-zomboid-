package rvfriends.compat;

import me.zed_0xff.zombie_buddy.Patch;

/** Keeps fileGuidTable paths written as "./" plus a plain relative path (PatchBundle's), which 42.23 drops. */
@Patch(className = "zombie.FileGuidTable", methodName = "dropEntriesWithUnsafePaths")
public class Patch_FileGuidTable {
    @Patch.OnEnter(skipOn = true)
    public static boolean enter(@Patch.This Object table, @Patch.Argument(0) String modId) {
        return GuidPaths.dropUnsafe(table, modId);
    }
}
