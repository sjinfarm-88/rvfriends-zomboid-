package rvfbodymodel;

import java.io.File;
import java.io.IOException;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.file.Files;
import java.util.List;
import zombie.core.skinnedmodel.visual.HumanVisual;
import zombie.core.skinnedmodel.visual.ItemVisual;

/** A body worn with elf ears folds its own ears away, under the skin of the elf ear piece. */
final class ElfEars {
    static final String FOLDED = "~ears";
    static final String ITEM_PREFIX = "RVFBodyModel.Ears_";
    private static final int MAGIC = 0x31455652;
    private static final int STRIDE = 6;
    private static final float CELL = 0.004f;
    private static final float SAME_POINT = 5e-5f;

    private ElfEars() {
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

    /** Per point: where it is and where it goes. */
    static float[] read(File file) throws IOException {
        ByteBuffer in = ByteBuffer.wrap(Files.readAllBytes(file.toPath())).order(ByteOrder.LITTLE_ENDIAN);
        if (in.getInt() != MAGIC) throw new IOException("not an ear file: " + file);
        float[] moves = new float[in.getInt() * STRIDE];
        in.asFloatBuffer().get(moves);
        return moves;
    }

    /** Moves the matching vertices in raw and returns how many; they keep their normals, so the skin around the ear shades as before. */
    static int fold(float[] moves, float[] headBind, float[] headOffset, float[] raw) {
        double[] toBind = new double[12], toRaw = new double[12];
        Affine.multiply(headBind, headOffset, toBind);
        Affine.invert(toBind, 0, toRaw);
        PointGrid grid = new PointGrid(moves, STRIDE, CELL);
        int[] idx = new int[1];
        float[] dist = new float[1], p = new float[3];
        int moved = 0;
        for (int v = 0; v < raw.length / 3; v++) {
            Affine.apply(toBind, 0, raw[v * 3], raw[v * 3 + 1], raw[v * 3 + 2], p, 0);
            if (grid.nearest(p[0], p[1], p[2], 1, SAME_POINT, idx, dist) == 0) continue;
            int m = idx[0] * STRIDE;
            Affine.apply(toRaw, 0, moves[m + 3], moves[m + 4], moves[m + 5], raw, v * 3);
            moved++;
        }
        return moved;
    }
}
