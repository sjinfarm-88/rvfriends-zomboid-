package rvfbodymodel;

import java.lang.reflect.Method;
import java.util.HashSet;
import java.util.Set;
import java.util.regex.Pattern;
import org.lwjgl.opengl.GL11;
import org.lwjgl.opengl.GL12;
import org.lwjgl.opengl.GL30;
import zombie.asset.AssetPath;
import zombie.core.textures.Texture;
import zombie.core.textures.TextureID;

/** Smaller copies of our pictures for characters further away. The game makes none for models, so fine skin glitters there and thin hair falls apart into dots. Render thread only. */
public final class SmallerCopies {
    private static final int ALL = 1000;
    private static final Pattern OURS = Pattern.compile(".*[/\\\\](RVFHair[/\\\\]Hair|Body[/\\\\]RVF|RVFFaces[/\\\\]Heads[/\\\\])\\w*(?<!_n)\\.png", Pattern.CASE_INSENSITIVE);
    private static final Set<Integer> made = new HashSet<>();

    private SmallerCopies() {
    }

    public static void loaded(TextureID picture) {
        if (ours(picture)) make(picture);
    }

    public static boolean ours(TextureID picture) {
        AssetPath file = picture.getPath();
        return file != null && OURS.matcher(file.getPath()).matches();
    }

    static void make(Texture texture) {
        make(texture.getTextureId());
    }

    private static void make(TextureID picture) {
        int id = picture.getID();
        int bound = GL11.glGetInteger(GL11.GL_TEXTURE_BINDING_2D);
        StainPainter.lastError();
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, id);
        GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL12.GL_TEXTURE_MAX_LEVEL, ALL);
        GL30.glGenerateMipmap(GL11.GL_TEXTURE_2D);
        boolean refused = StainPainter.lastError() != GL11.GL_NO_ERROR;
        if (refused) {
            GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL12.GL_TEXTURE_MAX_LEVEL, 0);
        } else {
            GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL11.GL_TEXTURE_MIN_FILTER, GL11.GL_LINEAR_MIPMAP_LINEAR);
            picture.setMinFilter(GL11.GL_LINEAR_MIPMAP_LINEAR);
        }
        made.add(id);
        lookAgain(id);
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, bound);
    }

    public static void forget(Texture texture) {
        if (texture == null || !gone(texture.getID())) return;
        int bound = GL11.glGetInteger(GL11.GL_TEXTURE_BINDING_2D);
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, texture.getID());
        GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL12.GL_TEXTURE_MAX_LEVEL, 0);
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, bound);
    }

    /** The graphics card gives a deleted picture's number to the next new one, which has no smaller copies. */
    public static boolean gone(int id) {
        if (made.isEmpty() || !made.remove(id)) return false;
        lookAgain(id);
        return true;
    }

    /** Viewpoint remembers for every picture whether it has smaller copies, from the first time it draws it. */
    private static void lookAgain(int id) {
        if (Viewpoint.FORGET == null) return;
        try {
            Viewpoint.FORGET.invoke(null, id);
        } catch (ReflectiveOperationException e) {
            throw new IllegalStateException(e);
        }
    }

    private static final class Viewpoint {
        static final Method FORGET = find();

        private static Method find() {
            try {
                Class<?> filter = Class.forName("viewpoint.render.TextureFilter", false, SmallerCopies.class.getClassLoader());
                Method forget = filter.getDeclaredMethod("forget", int.class);
                forget.setAccessible(true);
                return forget;
            } catch (ReflectiveOperationException | RuntimeException e) {
                return null;
            }
        }
    }
}
