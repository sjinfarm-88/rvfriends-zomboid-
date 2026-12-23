package rvfriends.normals;

import java.io.File;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;
import java.util.concurrent.ConcurrentLinkedQueue;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import org.lwjgl.opengl.GL;
import org.lwjgl.opengl.GL11;
import org.lwjgl.opengl.GL12;
import org.lwjgl.opengl.GL13;
import org.lwjgl.opengl.GL15;
import org.lwjgl.opengl.GL21;
import org.lwjgl.opengl.GL30;
import org.lwjgl.opengl.GL33;
import org.lwjgl.opengl.GL42;
import org.lwjgl.opengl.GL43;
import zombie.ZomboidFileSystem;

/** The normal maps on the graphics card, one layer each, found by the name of the colour texture they belong to. */
final class MapStore {
    private static final int FIRST_LAYERS = 4, MOST_LAYERS = 64;
    private static final int ROWS_A_FRAME = 256;
    private static final int TARGET = GL30.GL_TEXTURE_2D_ARRAY;
    private static final String FOLDER = "media/textures/";

    private static final class Entry {
        File file;
        NormalImage image;
        int layer = -1;
        boolean shown;
    }

    private final Map<String, Entry> byTexture = new HashMap<>();
    private final Map<File, Entry> byFile = new HashMap<>();
    private final ConcurrentLinkedQueue<Entry> decoded = new ConcurrentLinkedQueue<>();
    private final ExecutorService reader = Executors.newSingleThreadExecutor(task -> {
        Thread thread = new Thread(task, "RVF normal maps");
        thread.setDaemon(true);
        thread.setPriority(Thread.MIN_PRIORITY);
        return thread;
    });
    private int texture, sampler, layers, used;
    private Entry uploading;
    private int nextLevel, nextRow;

    /** 0 while the texture has no map, or its map is still on the way. */
    int number(String textureName) {
        if (textureName == null) {
            return 0;
        }
        Entry entry = byTexture.get(textureName);
        if (entry == null) {
            entry = find(textureName);
            byTexture.put(textureName, entry);
        }
        return entry.shown ? entry.layer + 1 : 0;
    }

    void uploadAndBind() {
        if (uploading == null) {
            uploading = decoded.poll();
            nextLevel = nextRow = 0;
        }
        if (uploading == null && texture == 0) {
            return;
        }
        int active = GL11.glGetInteger(GL13.GL_ACTIVE_TEXTURE);
        GL13.glActiveTexture(GL13.GL_TEXTURE0 + ShaderEdits.TEXTURE_UNIT);
        if (uploading != null) {
            uploadSome();
        }
        GL11.glBindTexture(TARGET, texture);
        GL33.glBindSampler(ShaderEdits.TEXTURE_UNIT, sampler);
        GL13.glActiveTexture(active);
    }

    private Entry find(String textureName) {
        String path = textureName.replace('\\', '/').toLowerCase(Locale.ENGLISH);
        int folder = path.lastIndexOf(FOLDER);
        path = folder < 0 ? FOLDER + path : path.substring(folder);
        path = path.endsWith(".png") ? path.substring(0, path.length() - 4) : path;
        String found = ZomboidFileSystem.instance.activeFileMap.get(path + "_n.png");
        if (found == null) {
            return new Entry();
        }
        return byFile.computeIfAbsent(new File(found), this::request);
    }

    private Entry request(File file) {
        Entry entry = new Entry();
        entry.file = file;
        reader.execute(() -> {
            try {
                entry.image = NormalImage.read(file);
                decoded.add(entry);
            } catch (Exception | OutOfMemoryError problem) {
                Log.say(file + " is not used: " + problem.getMessage());
            }
        });
        return entry;
    }

    private void uploadSome() {
        if (uploading.layer < 0) {
            if (used == MOST_LAYERS) {
                Log.say(uploading.file + " is not used: " + MOST_LAYERS + " maps are loaded already");
                uploading.image.free();
                uploading = null;
                return;
            }
            if (used == layers) {
                grow();
            }
            uploading.layer = used++;
        }
        int size = NormalImage.SIZE >> nextLevel, rows = Math.min(ROWS_A_FRAME, size - nextRow);
        GL11.glBindTexture(TARGET, texture);
        int unpack = GL11.glGetInteger(GL21.GL_PIXEL_UNPACK_BUFFER_BINDING);
        int alignment = GL11.glGetInteger(GL11.GL_UNPACK_ALIGNMENT);
        int rowLength = GL11.glGetInteger(GL11.GL_UNPACK_ROW_LENGTH);
        GL15.glBindBuffer(GL21.GL_PIXEL_UNPACK_BUFFER, 0);
        GL11.glPixelStorei(GL11.GL_UNPACK_ALIGNMENT, 1);
        GL11.glPixelStorei(GL11.GL_UNPACK_ROW_LENGTH, 0);
        GL12.glTexSubImage3D(TARGET, nextLevel, 0, nextRow, uploading.layer, size, rows, 1, GL30.GL_RG, GL11.GL_UNSIGNED_BYTE,
                uploading.image.levels[nextLevel].position(nextRow * size * 2));
        GL11.glPixelStorei(GL11.GL_UNPACK_ROW_LENGTH, rowLength);
        GL11.glPixelStorei(GL11.GL_UNPACK_ALIGNMENT, alignment);
        GL15.glBindBuffer(GL21.GL_PIXEL_UNPACK_BUFFER, unpack);
        nextRow += rows;
        if (nextRow == size) {
            nextRow = 0;
            nextLevel++;
        }
        if (nextLevel == NormalImage.LEVELS) {
            uploading.image.free();
            uploading.image = null;
            uploading.shown = true;
            Log.say(uploading.file + " is in use");
            uploading = null;
        }
    }

    private void grow() {
        int more = Math.max(FIRST_LAYERS, layers * 2), bigger = GL11.glGenTextures();
        GL11.glBindTexture(TARGET, bigger);
        GL42.glTexStorage3D(TARGET, NormalImage.LEVELS, GL30.GL_RG8, NormalImage.SIZE, NormalImage.SIZE, more);
        for (int level = 0; texture != 0 && level < NormalImage.LEVELS; level++) {
            int size = NormalImage.SIZE >> level;
            GL43.glCopyImageSubData(texture, TARGET, level, 0, 0, 0, bigger, TARGET, level, 0, 0, 0, size, size, layers);
        }
        if (texture != 0) {
            GL11.glDeleteTextures(texture);
        } else {
            sampler = makeSampler();
        }
        texture = bigger;
        layers = more;
    }

    private static int makeSampler() {
        int made = GL33.glGenSamplers();
        GL33.glSamplerParameteri(made, GL11.GL_TEXTURE_MIN_FILTER, GL11.GL_LINEAR_MIPMAP_LINEAR);
        GL33.glSamplerParameteri(made, GL11.GL_TEXTURE_MAG_FILTER, GL11.GL_LINEAR);
        GL33.glSamplerParameteri(made, GL11.GL_TEXTURE_WRAP_S, GL11.GL_REPEAT);
        GL33.glSamplerParameteri(made, GL11.GL_TEXTURE_WRAP_T, GL11.GL_REPEAT);
        if (GL.getCapabilities().GL_EXT_texture_filter_anisotropic) {
            GL33.glSamplerParameterf(made, 0x84FE, 8.0F);
        }
        return made;
    }
}
