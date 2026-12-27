package rvfriends.normals;

import java.awt.RenderingHints;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.nio.ByteBuffer;
import java.util.Arrays;
import javax.imageio.ImageIO;
import org.lwjgl.system.MemoryUtil;

final class NormalImage {
    static final int SMALL = 1024, LARGE = 2048, ROUGHEST = 200;
    private static final int SHINES_FROM = 224, FLAT = 128, USUAL = 150, GLOWS = 255;

    final int size;
    final ByteBuffer[] levels;
    private NormalImage surface;

    private NormalImage(int size, int levels) {
        this.size = size;
        this.levels = new ByteBuffer[levels];
    }

    NormalImage surface() {
        return surface;
    }

    static int levels(int size) {
        return Integer.numberOfTrailingZeros(size) + 1;
    }

    /** Either file may be null. The surface's green is roughness and its blue is metal, as in glTF. */
    static NormalImage read(byte[] reliefFile, byte[] surfaceFile) throws IOException {
        IOException problem = null;
        BufferedImage bumps = null, skin = null;
        try {
            bumps = reliefFile == null ? null : picture(reliefFile);
        } catch (IOException unreadable) {
            problem = unreadable;
        }
        try {
            skin = surfaceFile == null ? null : picture(surfaceFile);
        } catch (IOException unreadable) {
            problem = unreadable;
        }
        int size = Math.max(widest(bumps), widest(skin)) > SMALL ? LARGE : SMALL;
        int[] directions = null;
        try {
            directions = bumps == null ? null : directions(bumps, size, size);
        } catch (IOException notRelief) {
            problem = notRelief;
        }
        if (directions == null && skin == null) {
            throw problem;
        }
        if (problem != null) {
            Log.say("one of the two files is left out: " + problem.getMessage());
        }
        return packed(directions, skin == null ? null : sized(skin, size, size).getRGB(0, 0, size, size, null, 0, size), size);
    }

    private static NormalImage packed(int[] directions, int[] skins, int size) {
        byte[] level = new byte[size * size * 2], own = new byte[level.length];
        boolean anyOwn = skins != null;
        for (int i = 0; i < size * size; i++) {
            boolean shining = directions != null && shines(directions[i]);
            boolean flat = shining || directions == null;
            level[i * 2] = (byte) (flat ? FLAT : directions[i] >> 16);
            level[i * 2 + 1] = (byte) (flat ? FLAT : directions[i] >> 8);
            own[i * 2] = (byte) (shining ? GLOWS : skins == null ? USUAL : (skins[i] >> 8 & 255) * ROUGHEST / 255);
            own[i * 2 + 1] = (byte) (shining || skins == null ? 0 : skins[i]);
            anyOwn |= shining;
        }
        NormalImage image = new NormalImage(size, levels(size));
        image.surface = anyOwn ? new NormalImage(size, image.levels.length) : null;
        float[] steepness = anyOwn && skins != null ? steepness(level) : null;
        for (int i = 0; i < image.levels.length; i++) {
            int width = size >> i;
            image.levels[i] = direct(level);
            if (anyOwn) {
                image.surface.levels[i] = direct(i == 0 || steepness == null ? own : roughened(own, level, steepness));
                own = halved(own, width, width);
                steepness = steepness == null ? null : halved(steepness, width);
            }
            level = halved(level, width, width);
        }
        return image;
    }

    private static ByteBuffer direct(byte[] level) {
        return MemoryUtil.memAlloc(level.length).put(level).flip();
    }

    private static float[] steepness(byte[] level) {
        float[] steepness = new float[level.length / 2];
        for (int i = 0; i < steepness.length; i++) {
            steepness[i] = squared(level, i);
        }
        return steepness;
    }

    private static float squared(byte[] level, int texel) {
        float x = (level[texel * 2] & 255) / 127.5F - 1, y = (level[texel * 2 + 1] & 255) / 127.5F - 1;
        return x * x + y * y;
    }

    private static byte[] roughened(byte[] own, byte[] level, float[] steepness) {
        byte[] rougher = own.clone();
        for (int i = 0; i < steepness.length; i++) {
            int code = own[i * 2] & 255;
            float lostRelief = Math.max(steepness[i] - squared(level, i), 0);
            if (code < ROUGHEST && lostRelief > 0.0005F) {
                float rough = (float) code / ROUGHEST, spread = rough * rough * rough * rough + lostRelief;
                rougher[i * 2] = (byte) Math.round(Math.sqrt(Math.sqrt(Math.min(spread, 1))) * ROUGHEST);
            }
        }
        return rougher;
    }

    private static float[] halved(float[] level, int width) {
        int half = width / 2;
        float[] smaller = new float[half * half];
        for (int y = 0; y < half; y++) {
            for (int x = 0; x < half; x++) {
                int at = y * 2 * width + x * 2;
                smaller[y * half + x] = (level[at] + level[at + 1] + level[at + width] + level[at + width + 1]) / 4;
            }
        }
        return smaller;
    }

    private static int widest(BufferedImage picture) {
        return picture == null ? 0 : Math.max(picture.getWidth(), picture.getHeight());
    }

    static NormalImage readForPage(byte[] file, int width, int height, int pageWidth, int pageHeight, int levels) throws IOException {
        int[] pixels = directions(picture(file), width, height);
        byte[] level = new byte[pageWidth * pageHeight * 2];
        Arrays.fill(level, (byte) FLAT);
        for (int i = 0; i < pixels.length; i++) {
            if (!shines(pixels[i])) {
                int at = (i / width * pageWidth + i % width) * 2;
                level[at] = (byte) (pixels[i] >> 16);
                level[at + 1] = (byte) (pixels[i] >> 8);
            }
        }
        NormalImage image = new NormalImage(Math.max(width, height), levels);
        for (int i = 0; i < levels; i++) {
            byte[] signed = new byte[level.length];
            for (int at = 0; at < level.length; at++) {
                signed[at] = (byte) (level[at] ^ FLAT);
            }
            image.levels[i] = MemoryUtil.memAlloc(level.length).put(signed).flip();
            level = halved(level, pageWidth >> i, pageHeight >> i);
        }
        return image;
    }

    void free() {
        for (ByteBuffer level : levels) {
            MemoryUtil.memFree(level);
        }
        if (surface != null) {
            surface.free();
        }
    }

    private static BufferedImage picture(byte[] file) throws IOException {
        BufferedImage picture;
        try {
            picture = ImageIO.read(new ByteArrayInputStream(file));
        } catch (RuntimeException broken) {
            throw new IOException("broken picture", broken);
        }
        if (picture == null) {
            throw new IOException("not a picture");
        }
        return withoutAlpha(picture);
    }

    private static BufferedImage withoutAlpha(BufferedImage picture) {
        if (!picture.getColorModel().hasAlpha()) {
            return picture;
        }
        int width = picture.getWidth(), height = picture.getHeight();
        BufferedImage opaque = new BufferedImage(width, height, BufferedImage.TYPE_INT_RGB);
        opaque.setRGB(0, 0, width, height, picture.getRGB(0, 0, width, height, null, 0, width), 0, width);
        return opaque;
    }

    private static int[] directions(BufferedImage picture, int width, int height) throws IOException {
        int[] pixels = sized(picture, width, height).getRGB(0, 0, width, height, null, 0, width);
        if (!looksLikeNormals(pixels)) {
            throw new IOException("not a tangent-space normal map");
        }
        return pixels;
    }

    private static BufferedImage sized(BufferedImage picture, int width, int height) {
        BufferedImage sized = new BufferedImage(width, height, BufferedImage.TYPE_INT_RGB);
        var graphics = sized.createGraphics();
        graphics.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_BILINEAR);
        graphics.drawImage(picture, 0, 0, width, height, null);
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

    private static byte[] halved(byte[] level, int width, int height) {
        int half = width / 2, rows = height / 2;
        byte[] smaller = new byte[half * rows * 2];
        for (int y = 0; y < rows; y++) {
            for (int x = 0; x < half; x++) {
                for (int channel = 0; channel < 2; channel++) {
                    int at = (y * 2 * width + x * 2) * 2 + channel;
                    int sum = (level[at] & 255) + (level[at + 2] & 255) + (level[at + width * 2] & 255) + (level[at + width * 2 + 2] & 255);
                    smaller[(y * half + x) * 2 + channel] = (byte) ((sum + 2) / 4);
                }
            }
        }
        return smaller;
    }
}
