package rvfbodymodel;

import java.io.File;
import java.io.IOException;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;

/** A mesh can bring its own shape for each of our bodies, in a .fits file beside it. Then it is worn exactly as it was made. */
final class OwnFit {
    private static final int MAGIC = 0x46465652, NAME = 16;
    private static final float STEP = 1e-5f, SAME_POINT = 2e-5f, CELL = 0.01f;

    private final float[] points;
    private final short[] moves;

    private OwnFit(float[] points, short[] moves) {
        this.points = points;
        this.moves = moves;
    }

    /** Null when there is no such file for this mesh, or this body is not in it. */
    static OwnFit read(String meshFile, String body) throws IOException {
        File file = meshFile == null ? null : new File(meshFile.substring(0, meshFile.lastIndexOf('.') + 1) + "fits");
        if (file == null || !file.isFile()) return null;
        ByteBuffer in = ByteBuffer.wrap(Files.readAllBytes(file.toPath())).order(ByteOrder.LITTLE_ENDIAN);
        if (in.getInt() != MAGIC || in.getInt() != 1) throw new IOException("not a fits file of version 1: " + file);
        int n = in.getInt(), bodies = in.getInt();
        float[] points = new float[n * 3];
        for (int i = 0; i < points.length; i++) points[i] = in.getFloat();
        byte[] name = new byte[NAME];
        for (int b = 0; b < bodies; b++) {
            in.get(name);
            if (new String(name, StandardCharsets.US_ASCII).trim().equalsIgnoreCase(body)) {
                short[] moves = new short[n * 3];
                for (int i = 0; i < moves.length; i++) moves[i] = in.getShort();
                return new OwnFit(points, moves);
            }
            in.position(in.position() + n * 6);
        }
        return null;
    }

    /** Moves the points in raw. The game may turn a file's z round while it reads it. Says what is wrong and moves nothing when a point is not in the list. */
    String apply(float[] raw) {
        PointGrid grid = new PointGrid(points, 3, CELL);
        int[] found = new int[raw.length / 3];
        int plain = find(grid, raw, 1, found), z = 1;
        if (plain < found.length) {
            int turned = find(grid, raw, z = -1, found);
            if (turned < found.length) return "only " + Math.max(plain, turned) + " of its " + found.length + " points are in its fits file";
        }
        for (int v = 0; v < found.length; v++) {
            for (int k = 0; k < 3; k++) raw[v * 3 + k] += moves[found[v] * 3 + k] * STEP * (k == 2 ? z : 1);
        }
        return null;
    }

    private static int find(PointGrid grid, float[] raw, int z, int[] found) {
        int[] idx = new int[1];
        float[] dist = new float[1];
        int n = 0;
        for (int v = 0; v < found.length; v++) {
            if (grid.nearest(raw[v * 3], raw[v * 3 + 1], raw[v * 3 + 2] * z, 1, SAME_POINT, idx, dist) == 0) continue;
            found[v] = idx[0];
            n++;
        }
        return n;
    }
}
