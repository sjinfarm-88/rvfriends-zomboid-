package rvfriends.aim;

enum Feel {
    PLANTED(1.00, 0.12, 1.00),
    EARNED(0.55, 0.25, 0.55),
    RAW(0.08, 0.42, 1.00);

    static final int LONG_BURST_AFTER = 4;

    final double shareReturned, mostSideways, longBurst;

    Feel(double shareReturned, double mostSideways, double longBurst) {
        this.shareReturned = shareReturned;
        this.mostSideways = mostSideways;
        this.longBurst = longBurst;
    }
}
