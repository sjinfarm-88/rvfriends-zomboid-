package rvfriends.normals;

final class Places {
    static final int COUNT = 63;
    static final long LONG_UNSEEN_NANOS = 1_500_000_000L;

    static class Tenant {
        int layer = -1, number, count;
        long seen;
        boolean gaveWay;
    }

    private final Tenant[] tenants = new Tenant[COUNT];
    private boolean everFull;

    int take(Tenant newcomer, long now) {
        int best = longestUnseen(newcomer.count, now);
        for (int layer = best; best >= 0 && layer < best + newcomer.count; layer++) {
            clear(tenants[layer]);
            tenants[layer] = newcomer;
        }
        return best;
    }

    boolean haveRoom(int count, long now) {
        return longestUnseen(count, now) >= 0;
    }

    private int longestUnseen(int count, long now) {
        int best = -1;
        long longest = LONG_UNSEEN_NANOS - 1;
        for (int first = 0; first + count <= COUNT; first++) {
            long unseen = shortestUnseen(first, count, now);
            if (unseen > longest) {
                longest = unseen;
                best = first;
            }
        }
        return best;
    }

    private long shortestUnseen(int first, int count, long now) {
        long shortest = Long.MAX_VALUE;
        for (int layer = first; layer < first + count; layer++) {
            shortest = tenants[layer] == null ? shortest : Math.min(shortest, now - tenants[layer].seen);
        }
        return shortest;
    }

    private void clear(Tenant leaving) {
        if (leaving == null) {
            return;
        }
        for (int layer = 0; layer < COUNT; layer++) {
            tenants[layer] = tenants[layer] == leaving ? null : tenants[layer];
        }
        leaving.layer = -1;
        leaving.number = 0;
        leaving.gaveWay = true;
        if (!everFull) {
            everFull = true;
            Log.say("all " + COUNT + " places are taken: maps not seen for a while now give way to new ones");
        }
    }
}
