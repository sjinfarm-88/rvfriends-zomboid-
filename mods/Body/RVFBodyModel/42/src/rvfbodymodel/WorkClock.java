package rvfbodymodel;

import java.lang.management.ManagementFactory;
import java.lang.management.ThreadMXBean;

final class WorkClock {
    private static final ThreadMXBean THREADS = ManagementFactory.getThreadMXBean();
    private static final boolean COUNTS = THREADS.isCurrentThreadCpuTimeSupported() && THREADS.isThreadCpuTimeEnabled();

    private WorkClock() {
    }

    static long now() {
        return COUNTS ? THREADS.getCurrentThreadCpuTime() : System.nanoTime();
    }
}
