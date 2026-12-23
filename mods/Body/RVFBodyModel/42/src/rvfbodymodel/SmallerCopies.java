package rvfbodymodel;

import java.util.HashSet;
import java.util.Set;
import org.lwjgl.opengl.GL11;
import org.lwjgl.opengl.GL12;
import org.lwjgl.opengl.GL30;
import zombie.core.textures.Texture;

/** Smaller copies of our pictures for characters further away. The game makes none for models, so fine skin glitters there. Render thread only. */
public final class SmallerCopies {
    private static final int ALL = 1000;
    private static final Set<Integer> made = new HashSet<>();

    private SmallerCopies() {
    }

    static void makeOnce(Texture texture) {
        if (!made.contains(texture.getID())) make(texture);
    }

    static void make(Texture texture) {
        int bound = GL11.glGetInteger(GL11.GL_TEXTURE_BINDING_2D);
        StainPainter.lastError();
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, texture.getID());
        GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL12.GL_TEXTURE_MAX_LEVEL, ALL);
        GL30.glGenerateMipmap(GL11.GL_TEXTURE_2D);
        boolean refused = StainPainter.lastError() != GL11.GL_NO_ERROR;
        if (refused) GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL12.GL_TEXTURE_MAX_LEVEL, 0);
        else texture.getTextureId().setMinFilter(GL11.GL_LINEAR_MIPMAP_LINEAR);
        made.add(texture.getID());
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, bound);
    }

    /** The game uses its pictures again for something else. The copies of the old one must not show then. */
    public static void forget(Texture texture) {
        if (texture == null || made.isEmpty() || !made.remove(texture.getID())) return;
        int bound = GL11.glGetInteger(GL11.GL_TEXTURE_BINDING_2D);
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, texture.getID());
        GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL12.GL_TEXTURE_MAX_LEVEL, 0);
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, bound);
    }
}
