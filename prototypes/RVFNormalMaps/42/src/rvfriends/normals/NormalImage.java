package rvfriends.normals;

import java.awt.RenderingHints;
import java.awt.image.BufferedImage;
import java.io.File;
import java.io.IOException;
import java.nio.ByteBuffer;
import javax.imageio.ImageIO;
import org.lwjgl.system.MemoryUtil;

/** A normal map's red and green, at the store's size, with its smaller copies. */
final class NormalImage {
    static final int SIZE = 2048, LEVELS = 12;

    final ByteBuffer[] levels = new ByteBuffer[LEVELS];

    private NormalImage() {
    }

    static NormalImage read(File file) throws IOException {
        BufferedImage picture = ImageIO.read(file);
        if (picture == null) {
            throw new IOException("not a picture");
        }
        int[] pixels = sized(picture).getRGB(0, 0, SIZE, SIZE, null, 0, SIZE);
        if (!looksLikeNormals(pixels)) {
            throw new IOException("not a tangent-space normal map");
        }
        byte[] level = new byte[SIZE * SIZE * 2];
        for (int i = 0; i < pixels.length; i++) {
            level[i * 2] = (byte) (pixels[i] >> 16);
            level[i * 2 + 1] = (byte) (pixels[i] >> 8);
        }
        NormalImage image = new NormalImage();
        for (int i = 0, size = SIZE; i < LEVELS; i++, size /= 2) {
            image.levels[i] = MemoryUtil.memAlloc(level.length).put(level).flip();
            level = size > 1 ? halved(level, size) : level;
        }
        return image;
    }

    void free() {
        for (ByteBuffer level : levels) {
            MemoryUtil.memFree(level);
        }
    }

    private static BufferedImage sized(BufferedImage picture) {
        BufferedImage sized = new BufferedImage(SIZE, SIZE, BufferedImage.TYPE_INT_RGB);
        var graphics = sized.createGraphics();
        graphics.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_BILINEAR);
        graphics.drawImage(picture, 0, 0, SIZE, SIZE, null);
        graphics.dispose();
        return sized;
    }

    private static boolean looksLikeNormals(int[] pixels) {
        long red = 0, green = 0, blue = 0;
        for (int pixel : pixels) {
            red += pixel >> 16 & 255;
            green += pixel >> 8 & 255;
            blue += pixel & 255;
        }
        return blue / pixels.length > 170 && Math.abs(red / pixels.length - 128) < 30 && Math.abs(green / pixels.length - 128) < 30;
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
