package rvfriends.normals;

import org.lwjgl.opengl.GL11;
import org.lwjgl.opengl.GL15;
import org.lwjgl.opengl.GL21;

/** Hands over tightly packed pixels, and leaves the game's own way of handing them over as it was. */
final class PlainPixels {
    private static final int[] SETTINGS = {GL11.GL_UNPACK_ALIGNMENT, GL11.GL_UNPACK_ROW_LENGTH, GL11.GL_UNPACK_SKIP_ROWS, GL11.GL_UNPACK_SKIP_PIXELS};

    private PlainPixels() {
    }

    static void handOver(Runnable upload) {
        int buffer = GL11.glGetInteger(GL21.GL_PIXEL_UNPACK_BUFFER_BINDING);
        int[] before = new int[SETTINGS.length];
        for (int i = 0; i < before.length; i++) {
            before[i] = GL11.glGetInteger(SETTINGS[i]);
            GL11.glPixelStorei(SETTINGS[i], i == 0 ? 1 : 0);
        }
        GL15.glBindBuffer(GL21.GL_PIXEL_UNPACK_BUFFER, 0);
        upload.run();
        GL15.glBindBuffer(GL21.GL_PIXEL_UNPACK_BUFFER, buffer);
        for (int i = 0; i < before.length; i++) {
            GL11.glPixelStorei(SETTINGS[i], before[i]);
        }
    }
}
