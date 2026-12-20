package rvfriends.compat;

import zombie.FileGuidPair;
import zombie.FileGuidTable;
import zombie.ZomboidFileSystem;
import zombie.debug.DebugType;

public final class GuidPaths {
    public static boolean dropUnsafe(Object table, String modId) {
        try {
            java.util.Iterator<FileGuidPair> it = ((FileGuidTable) table).files.iterator();
            while (it.hasNext()) {
                FileGuidPair pair = it.next();
                if (isInsideGameFolder(pair.path)) continue;
                DebugType.Mod.error("mod %s fileGuidTable.xml: dropping guid %s, its path is not a plain relative path: %s",
                    modId, pair.guid, pair.path);
                it.remove();
            }
            return true;
        } catch (Throwable t) {
            System.out.println(CallSiteFixes.TAG + "fileGuidTable check unavailable, the game's own check runs: " + t);
            return false;
        }
    }

    public static boolean isInsideGameFolder(String path) {
        if (path == null) return false;
        String rest = path.startsWith("./") || path.startsWith(".\\") ? path.substring(2) : path;
        return ZomboidFileSystem.isPlainRelativePath(rest);
    }

    private GuidPaths() {}
}
