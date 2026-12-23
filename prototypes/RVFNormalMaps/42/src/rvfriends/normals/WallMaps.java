package rvfriends.normals;

import java.io.File;
import java.nio.ByteBuffer;
import java.nio.file.Files;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import java.util.concurrent.ExecutorService;
import org.lwjgl.opengl.GL11;
import org.lwjgl.opengl.GL30;
import org.lwjgl.opengl.GL31;
import org.lwjgl.opengl.GL33;
import org.lwjgl.opengl.GL44;
import org.lwjgl.opengl.GL45;
import viewpoint.render.PackData;

/** Normal maps for walls and other placed models. Viewpoint puts their pictures on shared pages; the maps lie at the same places of pages of their own. */
final class WallMaps {
    private static final int LEVELS = 4, GAP = 8;
    private static final int TEXELS_AT_ONCE = 2048 * 256;
    private static final long NANOS_BETWEEN = 5_000_000;

    private static final class Place {
        int page, x, y, width, height, artWidth, artHeight;
        File file;
        volatile NormalImage image;
        volatile boolean settled;
        boolean asked;
        int nextLevel, nextRow;

        boolean overlaps(Place other) {
            return page == other.page && x < other.x + other.width && other.x < x + width && y < other.y + other.height && other.y < y + height;
        }
    }

    private final ExecutorService reader;
    private final List<Place> waiting = new ArrayList<>();
    private int[] pages = new int[8];
    private int noMaps, sampler;
    private long lastUpload;
    private Thread drawing;

    WallMaps(ExecutorService reader) {
        this.reader = reader;
    }

    void placed(PackData picture, int page, int[] corner) {
        drawing = Thread.currentThread();
        Place place = new Place();
        place.page = page;
        place.x = corner[0];
        place.y = corner[1];
        place.width = picture.width() + GAP;
        place.height = picture.height() + GAP;
        for (Place old : waiting) {
            if (old.overlaps(place)) {
                drop(old);
            }
        }
        if (page < pages.length && pages[page] != 0) {
            flatten(pages[page], place);
        }
        place.artWidth = picture.artWidth();
        place.artHeight = picture.artHeight();
        String art = picture.art();
        if (!art.toLowerCase(Locale.ENGLISH).endsWith(".png") || art.indexOf('|') >= 0) {
            return;
        }
        place.file = new File(art.substring(0, art.length() - 4) + "_n.png");
        waiting.add(place);
    }

    /** Viewpoint asks for a page just before it draws from it. Others ask too, from threads that cannot draw. */
    void used(int page, int colours) {
        if (Thread.currentThread() != drawing) {
            return;
        }
        if (sampler == 0) {
            sampler = MapArray.makeSampler();
            noMaps = GL45.glCreateTextures(GL11.GL_TEXTURE_2D);
            GL45.glTextureStorage2D(noMaps, 1, GL31.GL_RG8_SNORM, 1, 1);
        }
        if (!waiting.isEmpty() && System.nanoTime() - lastUpload > NANOS_BETWEEN) {
            uploadSome(page, colours);
        }
        int maps = Settings.ON.get() && page < pages.length ? pages[page] : 0;
        GL45.glBindTextureUnit(ShaderEdits.WALL_UNIT, maps == 0 ? noMaps : maps);
        GL33.glBindSampler(ShaderEdits.WALL_UNIT, sampler);
    }

    private void read(Place place) {
        try {
            if (place.file.isFile()) {
                NormalImage image = NormalImage.readForPage(Files.readAllBytes(place.file.toPath()), place.artWidth, place.artHeight, place.width, place.height, LEVELS);
                synchronized (place) {
                    if (!place.settled) {
                        place.image = image;
                        return;
                    }
                }
                image.free();
            }
        } catch (Exception | OutOfMemoryError problem) {
            Log.say(place.file + " is not used: " + problem.getMessage());
        }
        place.settled = true;
    }

    private static void drop(Place place) {
        synchronized (place) {
            place.settled = true;
            if (place.image != null) {
                place.image.free();
                place.image = null;
            }
        }
    }

    private void uploadSome(int page, int colours) {
        waiting.removeIf(place -> place.settled);
        for (Place place : waiting) {
            if (!place.asked) {
                place.asked = true;
                reader.execute(() -> read(place));
            }
            if (place.page == page && place.image != null) {
                lastUpload = System.nanoTime();
                if (upload(place, mapsFor(page, colours))) {
                    drop(place);
                    waiting.remove(place);
                    Log.say(place.file + " is in use");
                }
                return;
            }
        }
    }

    private int mapsFor(int page, int colours) {
        if (page >= pages.length) {
            pages = Arrays.copyOf(pages, Math.max(page + 1, pages.length * 2));
        }
        if (pages[page] == 0) {
            int width = GL45.glGetTextureLevelParameteri(colours, 0, GL11.GL_TEXTURE_WIDTH);
            int height = GL45.glGetTextureLevelParameteri(colours, 0, GL11.GL_TEXTURE_HEIGHT);
            pages[page] = GL45.glCreateTextures(GL11.GL_TEXTURE_2D);
            GL45.glTextureStorage2D(pages[page], LEVELS, GL31.GL_RG8_SNORM, width, height);
            for (int level = 0; level < LEVELS; level++) {
                GL44.glClearTexImage(pages[page], level, GL30.GL_RG, GL11.GL_BYTE, (ByteBuffer) null);
            }
        }
        return pages[page];
    }

    private static boolean upload(Place place, int maps) {
        int level = place.nextLevel, width = place.width >> level, height = place.height >> level;
        int rows = Math.min(Math.max(TEXELS_AT_ONCE / width, 1), height - place.nextRow);
        ByteBuffer pixels = place.image.levels[level].position(place.nextRow * width * 2);
        PlainPixels.handOver(() -> GL45.glTextureSubImage2D(maps, level, place.x >> level, (place.y >> level) + place.nextRow, width, rows,
                GL30.GL_RG, GL11.GL_BYTE, pixels));
        place.nextRow += rows;
        if (place.nextRow == height) {
            place.nextRow = 0;
            place.nextLevel++;
        }
        return place.nextLevel == LEVELS;
    }

    private static void flatten(int maps, Place place) {
        for (int level = 0; level < LEVELS; level++) {
            GL44.glClearTexSubImage(maps, level, place.x >> level, place.y >> level, 0, place.width >> level, place.height >> level, 1,
                    GL30.GL_RG, GL11.GL_BYTE, (ByteBuffer) null);
        }
    }
}
