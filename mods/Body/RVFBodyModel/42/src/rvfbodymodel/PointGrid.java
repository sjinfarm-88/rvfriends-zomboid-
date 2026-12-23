package rvfbodymodel;

import java.util.Arrays;

final class PointGrid {
    private static final float ROUNDING = 1e-5f;

    private final float[] data;
    private final int stride;
    private final float cell;
    private final float minX, minY, minZ;
    private final int nx, ny, nz;
    private final int[] start;
    private final int[] items;

    PointGrid(float[] data, int stride, float cell) {
        this.data = data;
        this.stride = stride;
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
        if (outside(x - minX, nx) > reach || outside(y - minY, ny) > reach || outside(z - minZ, nz) > reach) return 0;
        int found = 0;
        int ix = (int) Math.floor((x - minX) / cell), iy = (int) Math.floor((y - minY) / cell), iz = (int) Math.floor((z - minZ) / cell);
        int maxRing = Math.max(Math.max(nx, ny), nz) + Math.max(Math.max(Math.abs(ix), Math.abs(iy)), Math.abs(iz));
        for (int ring = 0; ring <= maxRing; ring++) {
            float searched = Math.min(Math.min(inside(x - minX, ix, ring), inside(y - minY, iy, ring)), inside(z - minZ, iz, ring));
            if (searched > reach || found == k && searched > dist[k - 1]) break;
            for (int dz = -ring; dz <= ring; dz++) {
                int gz = iz + dz;
                if (gz < 0 || gz >= nz) continue;
                for (int dy = -ring; dy <= ring; dy++) {
                    int gy = iy + dy;
                    if (gy < 0 || gy >= ny) continue;
                    boolean face = Math.abs(dz) == ring || Math.abs(dy) == ring;
                    int step = face || ring == 0 ? 1 : 2 * ring;
                    for (int dx = -ring; dx <= ring; dx += step) {
                        int gx = ix + dx;
                        if (gx < 0 || gx >= nx) continue;
                        int c = index(gx, gy, gz);
                        for (int p = start[c]; p < start[c + 1]; p++) {
                            int i = items[p];
                            float ex = data[i * stride] - x, ey = data[i * stride + 1] - y, ez = data[i * stride + 2] - z;
                            float d = (float) Math.sqrt(ex * ex + ey * ey + ez * ez);
                            if (d > reach || (found == k && d >= dist[k - 1])) continue;
                            int at = found == k ? k - 1 : found++;
                            while (at > 0 && dist[at - 1] > d) {
                                dist[at] = dist[at - 1];
                                idx[at] = idx[at - 1];
                                at--;
                            }
                            dist[at] = d;
                            idx[at] = i;
                        }
                    }
                }
            }
        }
        return found;
    }
}
