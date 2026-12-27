package rvfriends.normals;

import java.io.File;
import java.io.IOException;
import java.nio.ByteBuffer;
import java.nio.file.Files;
import java.security.GeneralSecurityException;
import java.security.MessageDigest;
import java.util.Arrays;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.ConcurrentLinkedQueue;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.regex.Pattern;
import org.lwjgl.opengl.GL11;
import org.lwjgl.opengl.GL13;
import zombie.ZomboidFileSystem;

final class MapStore {
    private static final String FOLDER = "media/textures/";
    private static final Pattern VARIANT = Pattern.compile("(/rvfhair/[a-z]+)_[^/]+$|_(?:[abc1-9]|(?:high|wood|dark)elf[a-z]+)$");

    private static final class Entry extends Places.Tenant {
        File relief, surface;
        NormalImage image;
        volatile Entry same;
        boolean reliefDone;
        MapArray array;

        @Override
        public String toString() {
            return relief == null ? surface.toString() : surface == null ? relief.toString() : relief + " with " + surface.getName();
        }
    }

    private final MapArray small = new MapArray(NormalImage.SMALL, ShaderEdits.SMALL_UNIT);
    private final MapArray large = new MapArray(NormalImage.LARGE, ShaderEdits.LARGE_UNIT);
    private final Map<String, Entry> byTexture = new HashMap<>();
    private final Map<List<String>, Entry> byFiles = new HashMap<>();
    private final Map<ByteBuffer, Entry> byContent = new HashMap<>();
    private final ConcurrentLinkedQueue<Entry> decoded = new ConcurrentLinkedQueue<>();
    static final ExecutorService READER = Executors.newSingleThreadExecutor(task -> {
        Thread thread = new Thread(task, "RVF normal maps");
        thread.setDaemon(true);
        thread.setPriority(Thread.MIN_PRIORITY);
        return thread;
    });
    private final Set<String> said = new HashSet<>();
    private Entry uploading;

    int number(String textureName, long now) {
        if (textureName == null) {
            return 0;
        }
        Entry entry = byTexture.get(textureName);
        if (entry == null) {
            entry = find(textureName);
            byTexture.put(textureName, entry);
        }
        Entry shown = entry.same == null ? entry : entry.same;
        shown.seen = now;
        if (shown.gaveWay && shown.array.places.haveRoom(shown.count, now)) {
            shown.gaveWay = false;
            READER.execute(() -> read(shown));
        }
        return shown.number;
    }

    void uploadAndBind(long now) {
        int active = GL11.glGetInteger(GL13.GL_ACTIVE_TEXTURE);
        if (uploading == null) {
            uploading = decoded.poll();
        }
        if (uploading != null) {
            uploading.array = uploading.image.size == NormalImage.LARGE ? large : small;
            uploadSome(uploading.array, now);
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
        String relief = file(path, "_n.png"), surface = file(path, "_orm.png");
        return relief == null && surface == null ? new Entry() : byFiles.computeIfAbsent(Arrays.asList(relief, surface), this::request);
    }

    private static String file(String path, String ending) {
        String found = ZomboidFileSystem.instance.activeFileMap.get(path + ending);
        return found != null ? found : ZomboidFileSystem.instance.activeFileMap.get(VARIANT.matcher(path).replaceFirst("$1") + ending);
    }

    private Entry request(List<String> files) {
        Entry entry = new Entry();
        entry.relief = files.get(0) == null ? null : new File(files.get(0));
        entry.surface = files.get(1) == null ? null : new File(files.get(1));
        READER.execute(() -> read(entry));
        return entry;
    }

    private void read(Entry entry) {
        try {
            byte[] relief = bytes(entry.relief), surface = bytes(entry.surface);
            Entry first = byContent.putIfAbsent(ByteBuffer.wrap(fingerprint(relief, surface)), entry);
            if (first != null && first != entry) {
                entry.same = first;
                Log.say(entry + " is the same picture as " + first);
                return;
            }
            entry.image = NormalImage.read(relief, surface);
            decoded.add(entry);
        } catch (Exception | OutOfMemoryError problem) {
            Log.say(entry + " is not used: " + problem.getMessage());
        }
    }

    private static byte[] bytes(File file) throws IOException {
        return file == null ? null : Files.readAllBytes(file.toPath());
    }

    private static byte[] fingerprint(byte[] relief, byte[] surface) throws GeneralSecurityException {
        MessageDigest digest = MessageDigest.getInstance("SHA-256");
        digest.update(relief == null ? new byte[0] : digest.digest(relief));
        digest.update((byte) (surface == null ? 0 : 1));
        return digest.digest(surface == null ? new byte[0] : surface);
    }

    private void uploadSome(MapArray array, long now) {
        NormalImage surface = uploading.image.surface();
        if (uploading.layer < 0) {
            uploading.count = surface == null ? 1 : 2;
            uploading.layer = array.places.take(uploading, now);
            uploading.reliefDone = false;
        }
        boolean full = uploading.layer < 0;
        if (!full && !uploading.reliefDone) {
            uploading.reliefDone = array.upload(uploading.image, uploading.layer);
            if (!uploading.reliefDone || surface != null) {
                return;
            }
        } else if (!full && !array.upload(surface, uploading.layer + 1)) {
            return;
        }
        uploading.image.free();
        uploading.image = null;
        if (full) {
            uploading.gaveWay = true;
        } else {
            uploading.seen = now;
            uploading.number = uploading.layer + 1 | (array == large ? ShaderEdits.LARGE : 0) | (surface != null ? ShaderEdits.SURFACE : 0);
        }
        sayOnce(uploading + (full ? " waits for room: too many maps of its size are in view" : " is in use"));
        uploading = null;
    }

    private void sayOnce(String text) {
        if (said.add(text)) {
            Log.say(text);
        }
    }
}
