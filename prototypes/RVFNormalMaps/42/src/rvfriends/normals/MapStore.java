package rvfriends.normals;

import java.io.File;
import java.nio.ByteBuffer;
import java.nio.file.Files;
import java.security.MessageDigest;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;
import java.util.concurrent.ConcurrentLinkedQueue;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.regex.Pattern;
import org.lwjgl.opengl.GL11;
import org.lwjgl.opengl.GL13;
import zombie.ZomboidFileSystem;

/** Finds normal maps by the name of the colour texture they belong to, reads them and hands them to the graphics card. */
final class MapStore {
    private static final String FOLDER = "media/textures/";
    /** Pictures of one model that differ only in wear (_a to _c) or skin tone (_1 to _9) share the map without that ending. */
    private static final Pattern VARIANT = Pattern.compile("_[abc1-9]$");

    private static final class Entry {
        File file;
        NormalImage image;
        volatile Entry same;
        int layer = -1, number;
        boolean reliefDone;
    }

    private final MapArray small = new MapArray(NormalImage.SMALL, ShaderEdits.SMALL_UNIT);
    private final MapArray large = new MapArray(NormalImage.LARGE, ShaderEdits.LARGE_UNIT);
    private final Map<String, Entry> byTexture = new HashMap<>();
    private final Map<File, Entry> byFile = new HashMap<>();
    private final Map<ByteBuffer, Entry> byContent = new HashMap<>();
    private final ConcurrentLinkedQueue<Entry> decoded = new ConcurrentLinkedQueue<>();
    private final ExecutorService reader = Executors.newSingleThreadExecutor(task -> {
        Thread thread = new Thread(task, "RVF normal maps");
        thread.setDaemon(true);
        thread.setPriority(Thread.MIN_PRIORITY);
        return thread;
    });
    private Entry uploading;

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
        Entry same = entry.same;
        return same == null ? entry.number : same.number;
    }

    void uploadAndBind() {
        int active = GL11.glGetInteger(GL13.GL_ACTIVE_TEXTURE);
        if (uploading == null) {
            uploading = decoded.poll();
        }
        if (uploading != null) {
            uploadSome(uploading.image.size == NormalImage.LARGE ? large : small);
        }
        small.bind();
        large.bind();
        GL13.glActiveTexture(active);
    }

    private Entry find(String textureName) {
        String path = textureName.replace('\\', '/').toLowerCase(Locale.ENGLISH);
        int folder = path.lastIndexOf(FOLDER);
        path = folder < 0 ? FOLDER + path : path.substring(folder);
        path = path.endsWith(".png") ? path.substring(0, path.length() - 4) : path;
        String found = ZomboidFileSystem.instance.activeFileMap.get(path + "_n.png");
        if (found == null && VARIANT.matcher(path).find()) {
            found = ZomboidFileSystem.instance.activeFileMap.get(path.substring(0, path.length() - 2) + "_n.png");
        }
        return found == null ? new Entry() : byFile.computeIfAbsent(new File(found), this::request);
    }

    private Entry request(File file) {
        Entry entry = new Entry();
        entry.file = file;
        reader.execute(() -> read(entry));
        return entry;
    }

    private void read(Entry entry) {
        try {
            byte[] bytes = Files.readAllBytes(entry.file.toPath());
            Entry first = byContent.putIfAbsent(ByteBuffer.wrap(MessageDigest.getInstance("SHA-256").digest(bytes)), entry);
            if (first != null) {
                entry.same = first;
                Log.say(entry.file + " is the same picture as " + first.file.getName());
                return;
            }
            entry.image = NormalImage.read(bytes);
            decoded.add(entry);
        } catch (Exception | OutOfMemoryError problem) {
            Log.say(entry.file + " is not used: " + problem.getMessage());
        }
    }

    private void uploadSome(MapArray array) {
        NormalImage shine = uploading.image.shine();
        if (uploading.layer < 0) {
            uploading.layer = array.take(shine == null ? 1 : 2);
        }
        boolean full = uploading.layer < 0;
        if (!full && !uploading.reliefDone) {
            uploading.reliefDone = array.upload(uploading.image, uploading.layer);
            if (!uploading.reliefDone || shine != null) {
                return;
            }
        } else if (!full && !array.upload(shine, uploading.layer + 1)) {
            return;
        }
        uploading.image.free();
        uploading.image = null;
        if (!full) {
            uploading.number = uploading.layer + 1 | (array == large ? ShaderEdits.LARGE : 0) | (shine != null ? ShaderEdits.SHINES : 0);
        }
        Log.say(uploading.file + (full ? " is not used: " + "no room for more maps of its size" : " is in use"));
        uploading = null;
    }
}
