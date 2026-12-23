package rvfriends.normals;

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

/** The maps of one size on the graphics card: a layer each, and one more for a map that marks shining places. */
final class MapArray {
    static final int MOST_LAYERS = 63;
    private static final int FIRST_LAYERS = 4, TEXELS_A_FRAME = 2048 * 256;
    private static final int TARGET = GL30.GL_TEXTURE_2D_ARRAY;

    private final int size, unit;
    private int texture, sampler, layers, used;
    private int nextLevel, nextRow;

    MapArray(int size, int unit) {
        this.size = size;
        this.unit = unit;
    }

    /** The first of this many layers, or -1 when they don't fit. */
    int take(int count) {
        if (used + count > MOST_LAYERS) {
            return -1;
        }
        used += count;
        return used - count;
    }

    void bind() {
        if (texture != 0) {
            GL13.glActiveTexture(GL13.GL_TEXTURE0 + unit);
            GL11.glBindTexture(TARGET, texture);
            GL33.glBindSampler(unit, sampler);
        }
    }

    /** True once the last part of the picture is on the card. */
    boolean upload(NormalImage image, int layer) {
        GL13.glActiveTexture(GL13.GL_TEXTURE0 + unit);
        if (layer >= layers) {
            grow();
        }
        int width = size >> nextLevel, rows = Math.min(TEXELS_A_FRAME / width, width - nextRow);
        GL11.glBindTexture(TARGET, texture);
        int unpack = GL11.glGetInteger(GL21.GL_PIXEL_UNPACK_BUFFER_BINDING);
        int alignment = GL11.glGetInteger(GL11.GL_UNPACK_ALIGNMENT);
        int rowLength = GL11.glGetInteger(GL11.GL_UNPACK_ROW_LENGTH);
        GL15.glBindBuffer(GL21.GL_PIXEL_UNPACK_BUFFER, 0);
        GL11.glPixelStorei(GL11.GL_UNPACK_ALIGNMENT, 1);
        GL11.glPixelStorei(GL11.GL_UNPACK_ROW_LENGTH, 0);
        GL12.glTexSubImage3D(TARGET, nextLevel, 0, nextRow, layer, width, rows, 1, GL30.GL_RG, GL11.GL_UNSIGNED_BYTE,
                image.levels[nextLevel].position(nextRow * width * 2));
        GL11.glPixelStorei(GL11.GL_UNPACK_ROW_LENGTH, rowLength);
        GL11.glPixelStorei(GL11.GL_UNPACK_ALIGNMENT, alignment);
        GL15.glBindBuffer(GL21.GL_PIXEL_UNPACK_BUFFER, unpack);
        nextRow += rows;
        if (nextRow == width) {
            nextRow = 0;
            nextLevel++;
        }
        if (nextLevel < image.levels.length) {
            return false;
        }
        nextLevel = 0;
        return true;
    }

    private void grow() {
        int more = Math.min(MOST_LAYERS, Math.max(FIRST_LAYERS, layers * 2)), bigger = GL11.glGenTextures();
        int levels = NormalImage.levels(size);
        GL11.glBindTexture(TARGET, bigger);
        GL42.glTexStorage3D(TARGET, levels, GL30.GL_RG8, size, size, more);
        for (int level = 0; texture != 0 && level < levels; level++) {
            int width = size >> level;
            GL43.glCopyImageSubData(texture, TARGET, level, 0, 0, 0, bigger, TARGET, level, 0, 0, 0, width, width, layers);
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
