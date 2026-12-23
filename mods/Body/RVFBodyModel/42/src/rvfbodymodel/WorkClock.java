package rvfbodymodel;

import java.lang.management.ManagementFactory;
import java.lang.management.ThreadMXBean;

/** Counts only the time this thread really works. A loader thread that waits for a busy computer must not lose its piece of clothing for it. */
final class WorkClock {
    private static final ThreadMXBean THREADS = ManagementFactory.getThreadMXBean();
    private static final boolean COUNTS = THREADS.isCurrentThreadCpuTimeSupported() && THREADS.isThreadCpuTimeEnabled();

    private WorkClock() {
    }

    static long now() {
        return COUNTS ? THREADS.getCurrentThreadCpuTime() : System.nanoTime();
    }
}
