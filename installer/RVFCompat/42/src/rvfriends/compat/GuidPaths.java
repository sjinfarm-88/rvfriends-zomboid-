package rvfriends.compat;

import java.util.ArrayList;
import java.util.List;

import zombie.FileGuidPair;
import zombie.FileGuidTable;

public final class GuidPaths {
    private static final ThreadLocal<List<Object[]>> hidden = ThreadLocal.withInitial(ArrayList::new);

    public static void hideDotSlash(Object table) {
        List<Object[]> stripped = hidden.get();
        stripped.clear();
        try {
            for (FileGuidPair pair : ((FileGuidTable) table).files) {
                String rest = withoutDotSlash(pair.path);
                if (rest == null) continue;
                stripped.add(new Object[] {pair, pair.path});
                pair.path = rest;
            }
        } catch (Throwable t) {
            restoreDotSlash();
            System.out.println(CallSiteFixes.TAG + "fileGuidTable paths left as written, the game drops the \"./\" ones: " + t);
        }
    }

    public static void restoreDotSlash() {
        List<Object[]> stripped = hidden.get();
        for (Object[] entry : stripped) ((FileGuidPair) entry[0]).path = (String) entry[1];
        stripped.clear();
    }

    static String withoutDotSlash(String path) {
        if (path == null || !(path.startsWith("./") || path.startsWith(".\\"))) return null;
        return path.substring(2);
    }

    private GuidPaths() {}
}
