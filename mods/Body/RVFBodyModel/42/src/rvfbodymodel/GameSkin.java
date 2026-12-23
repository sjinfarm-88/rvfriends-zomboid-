package rvfbodymodel;

import java.io.File;
import java.io.IOException;
import java.nio.ByteBuffer;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import org.lwjgl.BufferUtils;
import org.lwjgl.opengl.GL11;
import rvfbodymodel.StainPainter.Pixels;
import zombie.ZomboidFileSystem;
import zombie.core.skinnedmodel.model.ModelInstanceTextureCreator;
import zombie.core.textures.ImageData;
import zombie.core.textures.Texture;

/** Faces from other mods are painted together with the game's skin around them. On our bodies that skin is left out, so that forehead, ears and neck keep our own. Render thread only. */
public final class GameSkin {
    private static final int TONES = 5;
    private static final int SAME = 6;
    private static final int OTHER = 26;
    private static final float WORTH_IT = 0.05f;
    private static final int KEPT = 12;
    private static final int GLANCE = 8;
    private static final int DRAWN_TO = 16;
    private static final Map<String, Face> faces = new LinkedHashMap<>(16, 0.75f, true) {
        @Override
        protected boolean removeEldestEntry(Map.Entry<String, Face> eldest) {
            if (size() <= KEPT) return false;
            eldest.getValue().free();
            return true;
        }
    };
    private static final Set<String> asTheyAre = new HashSet<>();
    private static final Map<String, List<Pixels>> skins = new HashMap<>();
    private static boolean broken;

    /** keep: how much of each dot is more than the game's skin. */
    private static final class Face {
        private final int width, height;
        private final byte[] keep;
        private Texture cut;
        private int shows;

        private Face(int width, int height, byte[] keep) {
            this.width = width;
            this.height = height;
            this.keep = keep;
        }

        private void free() {
            if (cut != null) cut.destroy();
            cut = null;
        }
    }

    private GameSkin() {
    }

    /** The picture without the game's skin, or the same picture when it is not a face or carries none of it. */
    public static Texture leftOut(ModelInstanceTextureCreator creator, Object item, Texture picture) {
        if (broken || picture == null || !picture.isReady() || picture.getID() <= 0) return picture;
        try {
            Stains.Face worn = Stains.faceOnOurSkin(creator, item);
            if (worn == null || asTheyAre.contains(worn.path())) return picture;
            Face face = faces.get(worn.path());
            if (face == null) {
                Pixels pixels = Pixels.of(worn.picture());
                Pixels skin = StainPainter.wholeFace(pixels) ? nearest(pixels, skins(worn.female())) : null;
                if (skin == null) {
                    asTheyAre.add(worn.path());
                    return picture;
                }
                faces.put(worn.path(), face = new Face(pixels.width(), pixels.height(), keep(pixels, skin)));
            }
            boolean asMade = picture.getID() == worn.picture();
            if (!asMade || face.cut == null || face.shows != worn.picture()) cut(face, picture);
            face.shows = asMade ? worn.picture() : 0;
            return face.cut;
        } catch (IOException | ReflectiveOperationException | RuntimeException e) {
            broken = true;
            System.out.println("[RVFBodyModel] painted faces keep the game's skin around them from now on: " + e);
            e.printStackTrace(System.out);
            return picture;
        }
    }

    /** The skin that most of the picture's dots are taken from, null when hardly any are. */
    static Pixels nearest(Pixels face, List<Pixels> skins) {
        Pixels best = null;
        float most = WORTH_IT;
        for (Pixels skin : skins) {
            int painted = 0, same = 0;
            for (int y = GLANCE / 2; y < face.height(); y += GLANCE) {
                for (int x = GLANCE / 2; x < face.width(); x += GLANCE) {
                    if (face.alpha(x, y) == 0) continue;
                    painted++;
                    if (skin.apart(face, x, y) <= SAME) same++;
                }
            }
            if (painted == 0 || (float) same / painted <= most) continue;
            most = (float) same / painted;
            best = skin;
        }
        return best;
    }

    static byte[] keep(Pixels face, Pixels skin) {
        byte[] keep = new byte[face.width() * face.height()];
        for (int y = 0; y < face.height(); y++) {
            for (int x = 0; x < face.width(); x++) {
                if (face.alpha(x, y) == 0) continue;
                float t = Math.max(0, Math.min(1, (skin.apart(face, x, y) - SAME) / (OTHER - SAME)));
                keep[y * face.width() + x] = (byte) Math.round(255 * t * t * (3 - 2 * t));
            }
        }
        return keep;
    }

    private static List<Pixels> skins(boolean female) throws IOException {
        String body = female ? "FemaleBody0" : "MaleBody0";
        List<Pixels> known = skins.get(body);
        if (known != null) return known;
        List<Pixels> read = new ArrayList<>();
        for (int tone = 1; tone <= TONES; tone++) {
            File file = new File(ZomboidFileSystem.instance.getString("media/textures/Body/" + body + tone + ".png"));
            if (file.isFile()) read.add(read(file));
        }
        skins.put(body, read);
        return read;
    }

    private static Pixels read(File file) throws IOException {
        ImageData image;
        try {
            image = Tones.read(file);
        } catch (Exception e) {
            throw new IOException("the game's skin " + file, e);
        }
        ByteBuffer from = image.getData().getBuffer(), rgba = BufferUtils.createByteBuffer(image.getWidth() * image.getHeight() * 4);
        byte[] row = new byte[image.getWidth() * 4];
        for (int y = 0; y < image.getHeight(); y++) {
            from.get(y * image.getWidthHW() * 4, row);
            rgba.put(y * row.length, row);
        }
        Pixels out = new Pixels(image.getWidth(), image.getHeight(), rgba);
        image.dispose();
        return out;
    }

    private static void cut(Face face, Texture picture) {
        Pixels all = Pixels.of(picture.getID());
        for (int y = 0; y < all.height(); y++) {
            for (int x = 0; x < all.width(); x++) {
                int keep = face.keep[y * face.height / all.height() * face.width + x * face.width / all.width()] & 0xFF;
                all.rgba().put((y * all.width() + x) * 4 + 3, (byte) (all.alpha(x, y) * keep / 255));
            }
        }
        if (face.cut == null || face.cut.getWidth() != all.width() || face.cut.getHeight() != all.height()) {
            face.free();
            face.cut = new Texture(all.width(), all.height(), DRAWN_TO);
        }
        int bound = GL11.glGetInteger(GL11.GL_TEXTURE_BINDING_2D);
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, face.cut.getID());
        GL11.glTexSubImage2D(GL11.GL_TEXTURE_2D, 0, 0, 0, all.width(), all.height(), GL11.GL_RGBA, GL11.GL_UNSIGNED_BYTE, all.rgba());
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, bound);
    }
}
