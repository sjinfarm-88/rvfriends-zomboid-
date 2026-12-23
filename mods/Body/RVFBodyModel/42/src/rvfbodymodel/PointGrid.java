package rvfbodymodel;

import java.util.Arrays;

final class PointGrid {
    private static final float ROUNDING = 1e-5f;

    private final float cell;
    private final float minX, minY, minZ;
    private final int nx, ny, nz;
    private final int[] start;
    private final int[] items;
    /** The points in the order of items, so that a search reads memory in one run. */
    private final float[] sorted;

    PointGrid(float[] data, int stride, float cell) {
        this.cell = cell;
        int n = data.length / stride;
        float[] lo = {Float.MAX_VALUE, Float.MAX_VALUE, Float.MAX_VALUE};
        float[] hi = {-Float.MAX_VALUE, -Float.MAX_VALUE, -Float.MAX_VALUE};
        for (int i = 0; i < n; i++) {
            for (int k = 0; k < 3; k++) {
                lo[k] = Math.min(lo[k], data[i * stride + k]);
                hi[k] = Math.max(hi[k], data[i * stride + k]);
            }
        }
        minX = lo[0];
        minY = lo[1];
        minZ = lo[2];
        nx = (int) ((hi[0] - lo[0]) / cell) + 1;
        ny = (int) ((hi[1] - lo[1]) / cell) + 1;
        nz = (int) ((hi[2] - lo[2]) / cell) + 1;
        int[] count = new int[nx * ny * nz + 1];
        int[] cellOf = new int[n];
        for (int i = 0; i < n; i++) {
            cellOf[i] = index(cx(data[i * stride]), cy(data[i * stride + 1]), cz(data[i * stride + 2]));
            count[cellOf[i] + 1]++;
        }
        for (int c = 0; c < nx * ny * nz; c++) count[c + 1] += count[c];
        start = count.clone();
        items = new int[n];
        int[] fill = Arrays.copyOf(count, count.length);
        for (int i = 0; i < n; i++) items[fill[cellOf[i]]++] = i;
        sorted = new float[n * 3];
        for (int p = 0; p < n; p++) System.arraycopy(data, items[p] * stride, sorted, p * 3, 3);
    }

    private int cx(float x) {
        return clamp((int) Math.floor((x - minX) / cell), nx);
    }

    private int cy(float y) {
        return clamp((int) Math.floor((y - minY) / cell), ny);
    }

    private int cz(float z) {
        return clamp((int) Math.floor((z - minZ) / cell), nz);
    }

    private static int clamp(int v, int n) {
        return v < 0 ? 0 : (v >= n ? n - 1 : v);
    }

    private int index(int x, int y, int z) {
        return (z * ny + y) * nx + x;
    }

    /** How far a point sits, along one axis, inside the block of cells that the rings before this one covered. */
    private float inside(float at, int i, int ring) {
        return Math.min(at - (i - ring + 1) * cell, (i + ring) * cell - at) - ROUNDING;
    }

    private float outside(float at, int n) {
        return Math.max(-at, at - n * cell) - ROUNDING;
    }

    int nearest(float x, float y, float z, int k, float reach, int[] idx, float[] dist) {
        return nearest(x, y, z, k, reach, reach, idx, dist);
    }

    /** As above, but finds nothing when no point lies within close. */
    int nearest(float x, float y, float z, int k, float close, float reach, int[] idx, float[] dist) {
        float ax = x - minX, ay = y - minY, az = z - minZ;
        if (outside(ax, nx) > close || outside(ay, ny) > close || outside(az, nz) > close) return 0;
        int found = 0;
        int ix = (int) Math.floor(ax / cell), iy = (int) Math.floor(ay / cell), iz = (int) Math.floor(az / cell);
        int maxRing = Math.max(Math.max(nx, ny), nz) + Math.max(Math.max(Math.abs(ix), Math.abs(iy)), Math.abs(iz));
        for (int ring = 0; ring <= maxRing; ring++) {
            float searched = Math.min(Math.min(inside(ax, ix, ring), inside(ay, iy, ring)), inside(az, iz, ring));
            if (searched > reach || found == k && searched > dist[k - 1] || searched > close && (found == 0 || dist[0] > close)) break;
            for (int gz = Math.max(0, iz - ring); gz <= Math.min(nz - 1, iz + ring); gz++) {
                float rz = gap(az, gz);
                for (int gy = Math.max(0, iy - ring); gy <= Math.min(ny - 1, iy + ring); gy++) {
                    float ry = gap(ay, gy), most = found == k ? dist[k - 1] : reach;
                    if (ry * ry + rz * rz > most * most) continue;
                    if (Math.abs(gz - iz) == ring || Math.abs(gy - iy) == ring) {
                        int from = Math.max(0, ix - ring), to = Math.min(nx - 1, ix + ring);
                        if (from <= to) found = take(index(from, gy, gz), index(to, gy, gz), x, y, z, k, reach, found, idx, dist);
                    } else {
                        if (ix - ring >= 0 && ix - ring < nx) found = take(index(ix - ring, gy, gz), index(ix - ring, gy, gz), x, y, z, k, reach, found, idx, dist);
                        if (ix + ring >= 0 && ix + ring < nx) found = take(index(ix + ring, gy, gz), index(ix + ring, gy, gz), x, y, z, k, reach, found, idx, dist);
                    }
                }
            }
        }
        return found == 0 || dist[0] > close ? 0 : found;
    }

    /** The least distance along one axis from a point to cell i. */
    private float gap(float at, int i) {
        return Math.max(0, Math.max(i * cell - at, at - (i + 1) * cell) - ROUNDING);
    }

    private int take(int firstCell, int lastCell, float x, float y, float z, int k, float reach, int found, int[] idx, float[] dist) {
        for (int p = start[firstCell], end = start[lastCell + 1]; p < end; p++) {
            float ex = sorted[p * 3] - x, ey = sorted[p * 3 + 1] - y, ez = sorted[p * 3 + 2] - z;
            float d = (float) Math.sqrt(ex * ex + ey * ey + ez * ez);
            if (d > reach || found == k && d >= dist[k - 1]) continue;
            int at = found == k ? k - 1 : found++;
            while (at > 0 && dist[at - 1] > d) {
                dist[at] = dist[at - 1];
                idx[at] = idx[at - 1];
                at--;
            }
            dist[at] = d;
            idx[at] = items[p];
        }
        return found;
    }
}
