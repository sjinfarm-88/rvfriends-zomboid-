package rvfbodymodel;

import java.io.DataInputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.IOException;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import zombie.ZomboidFileSystem;

/** A mesh can bring its own shape for each of our bodies and heads, in a .fits file beside it. Then it is worn exactly as it was made. */
final class OwnFit {
    private static final int MAGIC = 0x46465652, NAME = 16;
    private static final String HEAD = "Head_", EARS_BACK = "Tuck_", TUCKED = "_tucked";
    private static final Map<String, Boolean> fitsHeads = new ConcurrentHashMap<>();
    private static final float STEP = 1e-5f, SAME_POINT = 2e-5f, CELL = 0.01f;

    private final float[] points;
    private final short[] moves;

    private OwnFit(float[] points, short[] moves) {
        this.points = points;
        this.moves = moves;
    }

    /** True for a mesh with shapes of its own for some of our heads. */
    static boolean fitsHeads(String meshName) {
        return fitsHeads.computeIfAbsent(Masks.normal(meshName), mesh -> {
            try (DataInputStream in = new DataInputStream(new FileInputStream(ZomboidFileSystem.instance.getString("media/models_x/" + mesh + ".fits")))) {
                byte[] start = in.readNBytes(16);
                ByteBuffer counts = ByteBuffer.wrap(start).order(ByteOrder.LITTLE_ENDIAN);
                long points = counts.getInt(8);
                in.skipNBytes(points * 12);
                for (int b = counts.getInt(12); b > 0; b--) {
                    String name = name(in.readNBytes(NAME));
                    if (name.startsWith(HEAD) || name.startsWith(EARS_BACK)) return true;
                    in.skipNBytes(points * 6);
                }
            } catch (IOException | RuntimeException e) {
                return false;
            }
            return false;
        });
    }

    private static String name(byte[] letters) {
        return new String(letters, StandardCharsets.US_ASCII).trim();
    }

    /** The shape for the head that is worn, with its ears back or as they are, else the one for the body. */
    private static List<String> wanted(String body, String head) {
        List<String> names = new ArrayList<>();
        if (head != null) {
            boolean back = head.toLowerCase(Locale.ROOT).endsWith(TUCKED);
            String plain = back ? head.substring(0, head.length() - TUCKED.length()) : head;
            if (back) names.add(EARS_BACK + plain);
            names.add(HEAD + plain);
        }
        names.add(body);
        return names;
    }

    /** head: our separate head that is worn, or null. Null when there is no such file for this mesh, or neither head nor body is in it. */
    static OwnFit read(String meshFile, String body, String head) throws IOException {
        File file = meshFile == null ? null : new File(meshFile.substring(0, meshFile.lastIndexOf('.') + 1) + "fits");
        if (file == null || !file.isFile()) return null;
        ByteBuffer in = ByteBuffer.wrap(Files.readAllBytes(file.toPath())).order(ByteOrder.LITTLE_ENDIAN);
        if (in.getInt() != MAGIC || in.getInt() != 1) throw new IOException("not a fits file of version 1: " + file);
        int n = in.getInt(), bodies = in.getInt();
        float[] points = new float[n * 3];
        for (int i = 0; i < points.length; i++) points[i] = in.getFloat();
        List<String> wanted = wanted(body, head);
        int best = wanted.size(), start = in.position(), row = NAME + n * 6;
        for (int b = 0; b < bodies; b++) {
            byte[] letters = new byte[NAME];
            in.position(start + b * row).get(letters);
            String name = name(letters);
            for (int k = 0; k < best; k++) {
                if (!wanted.get(k).equalsIgnoreCase(name)) continue;
                best = k;
                in.mark();
            }
        }
        if (best == wanted.size()) return null;
        in.reset();
        short[] moves = new short[n * 3];
        for (int i = 0; i < moves.length; i++) moves[i] = in.getShort();
        return new OwnFit(points, moves);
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
