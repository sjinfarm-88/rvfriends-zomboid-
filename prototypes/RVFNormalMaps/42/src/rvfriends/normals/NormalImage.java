package rvfriends.normals;

import java.awt.RenderingHints;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.nio.ByteBuffer;
import javax.imageio.ImageIO;
import org.lwjgl.system.MemoryUtil;

/** A normal map's red and green, 1024 or 2048 wide, with its smaller copies. Where it is white, which no direction is, the model shines by itself. */
final class NormalImage {
    static final int SMALL = 1024, LARGE = 2048;
    private static final int SHINES_FROM = 224, FLAT = 128;

    final int size;
    final ByteBuffer[] levels;
    /** Its red says where the model shines, in one level only. Null for a map without such places. */
    private NormalImage shine;

    private NormalImage(int size, int levels) {
        this.size = size;
        this.levels = new ByteBuffer[levels];
    }

    NormalImage shine() {
        return shine;
    }

    static int levels(int size) {
        return Integer.numberOfTrailingZeros(size) + 1;
    }

    static NormalImage read(byte[] file) throws IOException {
        BufferedImage picture = ImageIO.read(new ByteArrayInputStream(file));
        if (picture == null) {
            throw new IOException("not a picture");
        }
        int size = Math.max(picture.getWidth(), picture.getHeight()) > SMALL ? LARGE : SMALL;
        int[] pixels = sized(picture, size).getRGB(0, 0, size, size, null, 0, size);
        if (!looksLikeNormals(pixels)) {
            throw new IOException("not a tangent-space normal map");
        }
        byte[] level = new byte[size * size * 2], shines = new byte[level.length];
        boolean anyShines = false;
        for (int i = 0; i < pixels.length; i++) {
            boolean shining = shines(pixels[i]);
            level[i * 2] = (byte) (shining ? FLAT : pixels[i] >> 16);
            level[i * 2 + 1] = (byte) (shining ? FLAT : pixels[i] >> 8);
            shines[i * 2] = (byte) (shining ? 255 : 0);
            anyShines |= shining;
        }
        NormalImage image = new NormalImage(size, levels(size));
        if (anyShines) {
            image.shine = new NormalImage(size, 1);
            image.shine.levels[0] = MemoryUtil.memAlloc(shines.length).put(shines).flip();
        }
        for (int i = 0; i < image.levels.length; i++, size /= 2) {
            image.levels[i] = MemoryUtil.memAlloc(level.length).put(level).flip();
            level = size > 1 ? halved(level, size) : level;
        }
        return image;
    }

    void free() {
        for (ByteBuffer level : levels) {
            MemoryUtil.memFree(level);
        }
        if (shine != null) {
            shine.free();
        }
    }

    private static BufferedImage sized(BufferedImage picture, int size) {
        BufferedImage sized = new BufferedImage(size, size, BufferedImage.TYPE_INT_RGB);
        var graphics = sized.createGraphics();
        graphics.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_BILINEAR);
        graphics.drawImage(picture, 0, 0, size, size, null);
        graphics.dispose();
        return sized;
    }

    private static boolean looksLikeNormals(int[] pixels) {
        long red = 0, green = 0, blue = 0, count = 0;
        for (int pixel : pixels) {
            if (shines(pixel)) {
                continue;
            }
            count++;
            red += pixel >> 16 & 255;
            green += pixel >> 8 & 255;
            blue += pixel & 255;
        }
        return count > 0 && blue / count > 170 && Math.abs(red / count - 128) < 30 && Math.abs(green / count - 128) < 30;
    }

    private static boolean shines(int pixel) {
        return (pixel & 255) >= SHINES_FROM && (pixel >> 8 & 255) >= SHINES_FROM && (pixel >> 16 & 255) >= SHINES_FROM;
    }

    private static byte[] halved(byte[] level, int size) {
        int half = size / 2;
        byte[] smaller = new byte[half * half * 2];
        for (int y = 0; y < half; y++) {
            for (int x = 0; x < half; x++) {
                for (int channel = 0; channel < 2; channel++) {
                    int at = (y * 2 * size + x * 2) * 2 + channel;
                    int sum = (level[at] & 255) + (level[at + 2] & 255) + (level[at + size * 2] & 255) + (level[at + size * 2 + 2] & 255);
                    smaller[(y * half + x) * 2 + channel] = (byte) ((sum + 2) / 4);
                }
            }
        }
        return smaller;
    }
}
