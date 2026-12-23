package rvfbodymodel;

import java.io.File;
import java.io.IOException;
import java.lang.reflect.Field;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.file.Files;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import zombie.characters.IsoGameCharacter;
import zombie.core.skinnedmodel.advancedanimation.AnimatedModel;
import zombie.core.skinnedmodel.model.CharacterMask;
import zombie.core.skinnedmodel.population.ClothingItem;
import zombie.core.skinnedmodel.visual.HumanVisual;
import zombie.core.skinnedmodel.visual.ItemVisual;
import zombie.core.skinnedmodel.visual.ItemVisuals;

/** A head of its own, worn as a body visual. The body leaves its own head out, and the head's neck follows the wearer's. */
final class Heads {
    static final String ITEM_PREFIX = "RVFBodyModel.Head_";
    private static final String FOLDER = "rvfbodymodel/heads/";
    private static final int MAGIC = 0x31485652;
    private static final float MM = 1f / 1840;
    private static final float SAME_POINT = 5e-5f;
    private static final float CELL = 0.004f;
    private static final float WIDE_CELL = 0.01f;
    private static final float ANYWHERE = 10f;
    private static final float FADE = 46 * MM;
    private static final float JOIN = 30 * MM;
    private static final int SKIN_K = 24;
    private static final int RING_K = 4;
    private static Field previewClothes;

    /** The wearer's own head points, and how the neck around the join differs from the one heads are built on. */
    static final class Neck {
        float[] ownHead;
        final float[] middle = new float[3];
        final float[] up = new float[3];
        /** Six numbers each: where the point was, how far it moved. */
        float[] skin;
        float[] ring;
        float[] ringNormals;
    }

    private Heads() {
    }

    static boolean worn(HumanVisual visual) {
        if (visual == null) return false;
        List<ItemVisual> shown = visual.getBodyVisuals();
        for (int i = 0; i < shown.size(); i++) {
            String type = shown.get(i).getItemType();
            if (type != null && type.startsWith(ITEM_PREFIX)) return true;
        }
        return false;
    }

    static boolean isHead(String meshName) {
        return meshName != null && meshName.replace('\\', '/').toLowerCase(Locale.ROOT).contains(FOLDER);
    }

    static boolean isHead(ClothingItem item) {
        return item != null && (isHead(item.maleModel) || isHead(item.femaleModel));
    }

    /** True when something worn, such as a closed helmet, hides the whole head. */
    static boolean covered(IsoGameCharacter chr) {
        if (chr == null) return false;
        ItemVisuals worn = new ItemVisuals();
        chr.getItemVisuals(worn);
        return covered(worn);
    }

    /** The preview's own getItemVisuals answers nothing, so its field is read. */
    static boolean covered(AnimatedModel preview) {
        if (preview == null) return false;
        try {
            if (previewClothes == null) {
                Field field = AnimatedModel.class.getDeclaredField("itemVisuals");
                field.setAccessible(true);
                previewClothes = field;
            }
            return previewClothes.get(preview) instanceof ItemVisuals worn && covered(worn);
        } catch (ReflectiveOperationException | RuntimeException e) {
            return false;
        }
    }

    private static boolean covered(ItemVisuals worn) {
        return !HumanVisual.GetMask(worn).isPartVisible(CharacterMask.Part.Head);
    }

    static boolean has(String body) {
        File file = Garments.changeFile(body, Garments.Change.HEAD_LEFT_OUT);
        return file != null && file.isFile();
    }

    static Neck read(File file) throws IOException {
        ByteBuffer in = ByteBuffer.wrap(Files.readAllBytes(file.toPath())).order(ByteOrder.LITTLE_ENDIAN);
        if (in.getInt() != MAGIC) throw new IOException("not a neck file: " + file);
        Neck neck = new Neck();
        neck.ownHead = floats(in, in.getInt() * 3);
        for (int k = 0; k < 3; k++) neck.middle[k] = in.getFloat();
        for (int k = 0; k < 3; k++) neck.up[k] = in.getFloat();
        neck.skin = floats(in, in.getInt() * 6);
        int ring = in.getInt();
        neck.ring = floats(in, ring * 6);
        neck.ringNormals = floats(in, ring * 3);
        return neck;
    }

    private static float[] floats(ByteBuffer in, int n) {
        float[] out = new float[n];
        for (int i = 0; i < n; i++) out[i] = in.getFloat();
        return out;
    }

    /** Collapses the triangles of the body's own head and returns how many. p: points in the bind pose. */
    static int leaveOut(Neck neck, float[] p, int[] elements) {
        PointGrid own = new PointGrid(neck.ownHead, 3, CELL);
        int[] idx = new int[1];
        float[] dist = new float[1];
        boolean[] head = new boolean[p.length / 3];
        for (int v = 0; v < head.length; v++) {
            head[v] = own.nearest(p[v * 3], p[v * 3 + 1], p[v * 3 + 2], 1, SAME_POINT, idx, dist) > 0;
        }
        int gone = 0;
        for (int t = 0; t + 2 < elements.length; t += 3) {
            if (!head[elements[t]] && !head[elements[t + 1]] && !head[elements[t + 2]]) continue;
            elements[t + 1] = elements[t + 2] = elements[t];
            gone++;
        }
        return gone;
    }

    /** The game's hair needs a skull 178 mm wide. Under hair of our own it gets its real width, 140 mm. */
    static void realSkull(float[] p, float[] n, int[] elements) {
        float[] was = p.clone();
        for (int i = 0; i < p.length; i += 3) {
            double x = p[i] / MM, y = p[i + 1] / MM, front = -p[i + 2] / MM;
            double sides = 0.145 * smooth(1585, 1665, y) * (1 - 0.45 * smooth(25, 60, front));
            double back = 13 * smooth(40, 150, -front) * smooth(1560, 1650, y);
            double top = 5 * smooth(1715, 1777, y) * smooth(-75, -20, -front - back);
            p[i] -= (float) (Math.signum(x) * Math.min(Math.abs(x), 82) * sides * MM);
            p[i + 1] -= (float) (top * MM);
            p[i + 2] -= (float) (back * MM);
        }
        turn(was, p, n, elements);
    }

    private static double smooth(double from, double to, double x) {
        double t = Math.max(0, Math.min(1, (x - from) / (to - from)));
        return t * t * (3 - 2 * t);
    }

    /** Brings a head's neck onto the wearer's: full at the join, nothing from 46 mm above it. p and n change in place. */
    static int toNeck(Neck neck, float[] p, float[] n, int[] elements) {
        int count = p.length / 3, moved = 0;
        float[] was = p.clone();
        int[] onRing = new int[count];
        Arrays.fill(onRing, -1);
        PointGrid skin = new PointGrid(neck.skin, 6, WIDE_CELL), ring = new PointGrid(neck.ring, 6, WIDE_CELL);
        int[] idx = new int[SKIN_K];
        float[] dist = new float[SKIN_K];
        double[] move = new double[3], join = new double[3];
        for (int v = 0; v < count; v++) {
            float x = was[v * 3], y = was[v * 3 + 1], z = was[v * 3 + 2];
            float up = (x - neck.middle[0]) * neck.up[0] + (y - neck.middle[1]) * neck.up[1] + (z - neck.middle[2]) * neck.up[2];
            if (up >= FADE) continue;
            if (ring.nearest(x, y, z, 1, SAME_POINT, idx, dist) > 0) {
                onRing[v] = idx[0];
                for (int k = 0; k < 3; k++) p[v * 3 + k] += neck.ring[idx[0] * 6 + 3 + k];
                moved++;
                continue;
            }
            int found = skin.nearest(x, y, z, SKIN_K, ANYWHERE, idx, dist);
            Arrays.fill(move, 0);
            double sum = 0;
            for (int j = 0; j < found; j++) {
                double d = dist[j] / MM, w = Math.exp(-d * d / 49) + 1e-9 * Math.exp(-d / 3);
                for (int k = 0; k < 3; k++) move[k] += w * neck.skin[idx[j] * 6 + 3 + k];
                sum += w;
            }
            double fade = 1 - Math.max(0, up / FADE);
            fade = fade * fade * (3 - 2 * fade);
            for (int k = 0; k < 3; k++) move[k] = sum > 0 ? move[k] / sum * fade : 0;
            if (up < JOIN) {
                double near = Math.exp(-Math.max(0, up / MM) / 5);
                found = ring.nearest(x, y, z, RING_K, ANYWHERE, idx, dist);
                Arrays.fill(join, 0);
                sum = 0;
                for (int j = 0; j < found; j++) {
                    double w = 1 / (dist[j] + 1e-6);
                    for (int k = 0; k < 3; k++) join[k] += w * neck.ring[idx[j] * 6 + 3 + k];
                    sum += w;
                }
                for (int k = 0; k < 3; k++) move[k] = move[k] * (1 - near) + join[k] / sum * near;
            }
            for (int k = 0; k < 3; k++) p[v * 3 + k] += (float) move[k];
            moved++;
        }
        turn(was, p, n, elements);
        for (int v = 0; v < count; v++) if (onRing[v] >= 0) System.arraycopy(neck.ringNormals, onRing[v] * 3, n, v * 3, 3);
        return moved;
    }

    /** How many places on the wearer's neck ring no point of the head reaches. */
    static int openJoins(Neck neck, float[] p) {
        PointGrid head = new PointGrid(p, 3, CELL);
        int[] idx = new int[1];
        float[] dist = new float[1];
        int open = 0;
        for (int r = 0; r < neck.ring.length; r += 6) {
            if (head.nearest(neck.ring[r] + neck.ring[r + 3], neck.ring[r + 1] + neck.ring[r + 4], neck.ring[r + 2] + neck.ring[r + 5], 1, SAME_POINT, idx, dist) == 0) open++;
        }
        return open;
    }

    /** Turns each normal as far as the surface under it has turned. A point without one gets the surface's own. */
    private static void turn(float[] was, float[] now, float[] n, int[] elements) {
        boolean[] all = new boolean[was.length / 3];
        Arrays.fill(all, true);
        int[] first = Clearance.copiesOf(was, all);
        double[] before = facing(was, first, elements), after = facing(now, first, elements);
        double[] cross = new double[3], out = new double[3];
        for (int v = 0; v < first.length; v++) {
            int f = first[v] * 3;
            if (n[v * 3] * n[v * 3] + n[v * 3 + 1] * n[v * 3 + 1] + n[v * 3 + 2] * n[v * 3 + 2] < 0.25f) {
                boolean known = length(after, f) > 0.5;
                for (int k = 0; k < 3; k++) n[v * 3 + k] = known ? (float) after[f + k] : k == 1 ? 1 : 0;
                continue;
            }
            double cos = 0, along = 0;
            for (int k = 0; k < 3; k++) {
                int a = (k + 1) % 3, b = (k + 2) % 3;
                cross[k] = before[f + a] * after[f + b] - before[f + b] * after[f + a];
                cos += before[f + k] * after[f + k];
            }
            boolean flat = length(before, f) < 0.5 || length(after, f) < 0.5;
            if (flat || cos > 1 - 1e-12 || cos < -0.99) continue;
            for (int k = 0; k < 3; k++) along += cross[k] * n[v * 3 + k];
            double length = 0;
            for (int k = 0; k < 3; k++) {
                int a = (k + 1) % 3, b = (k + 2) % 3;
                out[k] = n[v * 3 + k] * cos + cross[a] * n[v * 3 + b] - cross[b] * n[v * 3 + a] + cross[k] * along / (1 + cos);
                length += out[k] * out[k];
            }
            length = Math.sqrt(length) + 1e-12;
            for (int k = 0; k < 3; k++) n[v * 3 + k] = (float) (out[k] / length);
        }
    }

    private static double length(double[] p, int at) {
        return Math.sqrt(p[at] * p[at] + p[at + 1] * p[at + 1] + p[at + 2] * p[at + 2]);
    }

    /** Which way the surface faces at each place, 0 where two sides cancel out, as on a sheet drawn from both sides. */
    private static double[] facing(float[] p, int[] first, int[] elements) {
        double[] out = new double[p.length], e = new double[6], c = new double[3];
        for (int t = 0; t + 2 < elements.length; t += 3) {
            for (int k = 0; k < 3; k++) {
                e[k] = p[elements[t + 1] * 3 + k] - p[elements[t] * 3 + k];
                e[3 + k] = p[elements[t + 2] * 3 + k] - p[elements[t] * 3 + k];
            }
            for (int k = 0; k < 3; k++) c[k] = e[(k + 1) % 3] * e[3 + (k + 2) % 3] - e[(k + 2) % 3] * e[3 + (k + 1) % 3];
            for (int j = t; j < t + 3; j++) for (int k = 0; k < 3; k++) out[first[elements[j]] * 3 + k] += c[k];
        }
        for (int v = 0; v < out.length; v += 3) {
            double length = length(out, v);
            for (int k = v; k < v + 3; k++) out[k] = length > 1e-14 ? out[k] / length : 0;
        }
        return out;
    }
}
