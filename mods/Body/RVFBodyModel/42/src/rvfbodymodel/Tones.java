package rvfbodymodel;

import java.io.BufferedInputStream;
import java.io.DataInputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.IOException;
import java.nio.ByteBuffer;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.zip.GZIPInputStream;
import zombie.core.textures.ImageData;

/** Each body and head has one skin picture. Its other tones are small stand-in files, painted from that picture while the game loads them. */
public final class Tones {
    static final String TONE = "(?:[1-5]|(?:High|Wood|Dark)Elf[A-Z][a-z]+)";
    private static final Pattern STAND_IN = Pattern.compile("(.*[/\\\\])(RVF(?:Head)?_\\w+)_(" + TONE + ")\\.png");
    private static final Pattern FAMILY = Pattern.compile("RVF_[FM](?=_)");
    private static final int MAGIC = 0x52565431;

    private Tones() {
    }

    /** The picture the game asked for, in place of the stand-in it has just loaded. */
    public static Object painted(String path, Object loaded) {
        Matcher name = path == null || !(loaded instanceof ImageData) ? null : STAND_IN.matcher(path);
        if (name == null || !name.matches()) return loaded;
        File picture = new File(name.group(1) + name.group(2) + ".png");
        if (!picture.isFile()) return loaded;
        ImageData whole = null;
        try {
            whole = read(picture);
            Table table = Table.read(tableFor(picture, name.group(2)), name.group(3));
            if (table != null) table.paint(whole.getData().getBuffer(), whole.getWidth(), whole.getHeight(), whole.getWidthHW());
            ((ImageData) loaded).dispose();
            return whole;
        } catch (Exception e) {
            System.out.println("[RVFBodyModel] " + picture.getName() + " stays without the tone " + name.group(3) + ": " + e);
            return whole == null ? loaded : whole;
        }
    }

    static ImageData read(File picture) throws Exception {
        try (BufferedInputStream in = new BufferedInputStream(new FileInputStream(picture))) {
            return new ImageData(in, false);
        }
    }

    private static File tableFor(File picture, String name) {
        File folder = new File(picture.getParentFile().getParentFile().getParentFile(), "RVFBodyModel/tones");
        File own = new File(folder, name + ".bin");
        Matcher family = FAMILY.matcher(name);
        return own.isFile() || !family.lookingAt() ? own : new File(folder, family.group() + ".bin");
    }

    /** What each colour of the picture becomes in one tone: a cube of colours for every box of the picture, a later box over an earlier one. */
    static final class Table {
        private final int steps;
        private final float[][] boxes;
        private final byte[][] cubes;

        private Table(int steps, float[][] boxes, byte[][] cubes) {
            this.steps = steps;
            this.boxes = boxes;
            this.cubes = cubes;
        }

        static Table read(File file, String tone) throws IOException {
            try (DataInputStream in = new DataInputStream(new GZIPInputStream(new FileInputStream(file), 1 << 16))) {
                if (in.readInt() != MAGIC) throw new IOException("not a table of tones: " + file.getName());
                int steps = in.readUnsignedByte(), count = in.readUnsignedByte(), tones = in.readUnsignedByte();
                float[][] boxes = new float[count][10];
                for (float[] box : boxes) for (int i = 0; i < box.length; i++) box[i] = in.readFloat();
                int size = steps * steps * steps * 3;
                for (int t = 0; t < tones; t++) {
                    boolean wanted = in.readUTF().equals(tone);
                    byte[][] cubes = new byte[count][size];
                    for (byte[] cube : cubes) in.readFully(cube);
                    if (wanted) return new Table(steps, boxes, cubes);
                }
            }
            return null;
        }

        /** Every box starts from the colours of the file, so the boxes are set aside before the first one is painted. */
        void paint(ByteBuffer pixels, int width, int height, int stride) {
            Area[] areas = new Area[boxes.length];
            for (int b = 0; b < boxes.length; b++) areas[b] = new Area(boxes[b], width, height, stride);
            byte[][] kept = new byte[boxes.length][];
            for (int b = 1; b < boxes.length; b++) kept[b] = areas[b].read(pixels);
            for (int b = 0; b < boxes.length; b++) paint(pixels, areas[b], kept[b], boxes[b], cubes[b]);
        }

        private void paint(ByteBuffer pixels, Area area, byte[] kept, float[] box, byte[] cube) {
            int[][] cell = new int[3][256];
            float[][] part = new float[3][256];
            int[] step = {steps * steps * 3, steps * 3, 3};
            for (int c = 0; c < 3; c++) {
                for (int v = 0; v < 256; v++) {
                    float at = Math.max(0, Math.min(1, (v - box[4 + c]) / (box[7 + c] - box[4 + c]))) * (steps - 1);
                    int low = Math.min(steps - 2, (int) at);
                    cell[c][v] = low * step[c];
                    part[c][v] = at - low;
                }
            }
            byte[] row = new byte[area.rowLength];
            for (int y = 0; y < area.rows; y++) {
                if (kept == null) pixels.get(area.start(y), row);
                else System.arraycopy(kept, y * row.length, row, 0, row.length);
                int last = -1, painted = 0;
                for (int i = 0; i < row.length; i += 4) {
                    int r = row[i] & 0xff, g = row[i + 1] & 0xff, b = row[i + 2] & 0xff, colour = r << 16 | g << 8 | b;
                    if (colour != last) painted = mixed(cube, cell[0][r] + cell[1][g] + cell[2][b], step, part[0][r], part[1][g], part[2][b]);
                    last = colour;
                    row[i] = (byte) (painted >> 16);
                    row[i + 1] = (byte) (painted >> 8);
                    row[i + 2] = (byte) painted;
                }
                pixels.put(area.start(y), row);
            }
        }

        private static int mixed(byte[] cube, int at, int[] step, float r, float g, float b) {
            int out = 0;
            for (int c = 0; c < 3; c++, at++) {
                float dark = line(cube, at, step, g, b), light = line(cube, at + step[0], step, g, b);
                out = out << 8 | Math.round(dark + (light - dark) * r);
            }
            return out;
        }

        private static float line(byte[] cube, int at, int[] step, float g, float b) {
            float near = (cube[at] & 0xff) * (1 - b) + (cube[at + step[2]] & 0xff) * b;
            at += step[1];
            return near * (1 - g) + ((cube[at] & 0xff) * (1 - b) + (cube[at + step[2]] & 0xff) * b) * g;
        }
    }

    /** The part of a picture's memory that a box covers. */
    private static final class Area {
        private final int first, stride, rowLength, rows;

        Area(float[] box, int width, int height, int stride) {
            int x0 = Math.round(box[0] * width), y0 = Math.round(box[1] * height);
            this.stride = stride * 4;
            first = y0 * this.stride + x0 * 4;
            rowLength = (Math.round(box[2] * width) - x0) * 4;
            rows = Math.round(box[3] * height) - y0;
        }

        int start(int row) {
            return first + row * stride;
        }

        byte[] read(ByteBuffer pixels) {
            byte[] out = new byte[rows * rowLength];
            for (int y = 0; y < rows; y++) pixels.get(start(y), out, y * rowLength, rowLength);
            return out;
        }
    }
}
