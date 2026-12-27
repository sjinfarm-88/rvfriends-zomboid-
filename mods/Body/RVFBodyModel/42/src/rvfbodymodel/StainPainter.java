package rvfbodymodel;

import java.io.BufferedInputStream;
import java.io.DataInputStream;
import java.io.File;
import java.io.IOException;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.file.Files;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.zip.GZIPInputStream;
import org.lwjgl.BufferUtils;
import org.lwjgl.opengl.GL11;
import org.lwjgl.opengl.GL12;
import org.lwjgl.opengl.GL13;
import org.lwjgl.opengl.GL14;
import org.lwjgl.opengl.GL15;
import org.lwjgl.opengl.GL20;
import org.lwjgl.opengl.GL30;

/** Paints blood, dirt, stubble and make-up onto a finished skin picture, with outlines as sharp as that picture, and cleans up the edges of painted clothes. Render thread only. */
final class StainPainter {
    private static final int MAGIC = 0x54535652;
    private static final int CORNER_BYTES = 14;
    private static final int SMALLEST_COVER = 256;
    private static final int LARGEST_COVER = 1024;
    private static final int CELLS = 64;
    private static final int FAINT = 8;
    private static final int SOLID = 230;
    /** Forehead, both cheeks, nose and chin in the game's skin layout. */
    private static final float[][] FACE_SPOTS = {{0.498f, 0.12f}, {0.459f, 0.16f}, {0.537f, 0.16f}, {0.498f, 0.156f}, {0.498f, 0.188f}};
    private static final int[][] EDGES = {{0, 0}, {1, 0}, {-1, 0}, {0, 1}, {0, -1}, {1, 1}, {-1, 1}, {1, -1}, {-1, -1}};

    /** One body part's share of the blood or dirt. mask: texture id. */
    record Part(int mask, float amount) {
    }

    /** What happens to a picture's outline on the way. The numbers go to the shader. */
    enum Edge { SOFT, CRISP, HAIRS, AS_DRAWN }

    /** One picture. map: where it goes when it has a layout of its own, null for the game's layout. */
    record Paint(int picture, File map, float red, float green, float blue, float hue, Edge edge) {
    }

    /** Everything on one skin. Texture ids; 0 where there is none. */
    record Job(int target, int clean, int size, File mesh, int bloodPicture, List<Part> blood, int dirtPicture, List<Part> dirt, List<Paint> paints) {
    }

    private record Mesh(int vao, int corners) {
    }

    private static final Map<File, Mesh> meshes = new HashMap<>();
    private static boolean failed;
    private static int coverProgram;
    private static int clothProgram;
    private static int stainProgram;
    private static int emptyVao;
    private static int cover;
    private static int hidden;
    private static int coverSize;
    private static int frame;
    private static int stencil;
    private static int stencilSize;

    private StainPainter() {
    }

    /** False when this graphics driver does not take our shaders. */
    static boolean ready() {
        if (failed) return false;
        int program = GL11.glGetInteger(GL20.GL_CURRENT_PROGRAM), bound = GL11.glGetInteger(GL11.GL_TEXTURE_BINDING_2D);
        try {
            prepare();
        } catch (IllegalStateException e) {
            failed = true;
            System.out.println("[RVFBodyModel] blood and painted clothes stay as the game paints them: " + e.getMessage());
        }
        GL20.glUseProgram(program);
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, bound);
        return !failed;
    }

    /** The latest graphics error, with all of them cleared. The game leaves some of its own behind. */
    static int lastError() {
        int error = GL11.GL_NO_ERROR;
        for (int next; (next = GL11.glGetError()) != GL11.GL_NO_ERROR; ) error = next;
        return error;
    }

    /** What a picture in the game's layout has for a mesh: nothing, some marks, or a complete face with its own eyes and nose. */
    enum Reach { NOTHING, MARKS, WHOLE_FACE }

    static Reach reach(File file, int picture) throws IOException {
        Pixels p = Pixels.of(picture);
        if (wholeFace(p)) return Reach.WHOLE_FACE;
        boolean[] used = used(columns(file));
        for (int y = 0; y < p.height; y++) {
            for (int x = 0; x < p.width; x++) {
                if (p.alpha(x, y) > FAINT && used[y * CELLS / p.height * CELLS + x * CELLS / p.width]) return Reach.MARKS;
            }
        }
        return Reach.NOTHING;
    }

    static boolean wholeFace(Pixels p) {
        for (float[] spot : FACE_SPOTS) if (p.alpha((int) (spot[0] * p.width), (int) (spot[1] * p.height)) <= SOLID) return false;
        return true;
    }

    /** A picture read back from the graphics card. */
    record Pixels(int width, int height, ByteBuffer rgba) {
        static Pixels of(int picture) {
            int bound = GL11.glGetInteger(GL11.GL_TEXTURE_BINDING_2D);
            GL11.glBindTexture(GL11.GL_TEXTURE_2D, picture);
            int width = GL11.glGetTexLevelParameteri(GL11.GL_TEXTURE_2D, 0, GL11.GL_TEXTURE_WIDTH);
            int height = GL11.glGetTexLevelParameteri(GL11.GL_TEXTURE_2D, 0, GL11.GL_TEXTURE_HEIGHT);
            ByteBuffer rgba = BufferUtils.createByteBuffer(width * height * 4);
            GL11.glGetTexImage(GL11.GL_TEXTURE_2D, 0, GL11.GL_RGBA, GL11.GL_UNSIGNED_BYTE, rgba);
            GL11.glBindTexture(GL11.GL_TEXTURE_2D, bound);
            if (width == 0 || height == 0) throw new IllegalStateException("picture " + picture + " is empty");
            return new Pixels(width, height, rgba);
        }

        int alpha(int x, int y) {
            return rgba.get((y * width + x) * 4 + 3) & 0xFF;
        }

        /** How far a dot of another picture is from the colour here at the same place, by its worst channel. */
        float apart(Pixels other, int x, int y) {
            float u = Math.max(0, Math.min(width - 1, (x + 0.5f) * width / other.width - 0.5f)), v = Math.max(0, Math.min(height - 1, (y + 0.5f) * height / other.height - 0.5f));
            int x0 = Math.min(width - 2, (int) u), y0 = Math.min(height - 2, (int) v), at = (y0 * width + x0) * 4, from = (y * other.width + x) * 4;
            float worst = 0;
            for (int c = 0; c < 3; c++, at++, from++) {
                float upper = mix(rgba.get(at) & 0xFF, rgba.get(at + 4) & 0xFF, u - x0), lower = mix(rgba.get(at + width * 4) & 0xFF, rgba.get(at + width * 4 + 4) & 0xFF, u - x0);
                worst = Math.max(worst, Math.abs(mix(upper, lower, v - y0) - (other.rgba.get(from) & 0xFF)));
            }
            return worst;
        }

        private static float mix(float a, float b, float t) {
            return a + (b - a) * t;
        }
    }

    private static boolean[] used(ByteBuffer columns) {
        boolean[] used = new boolean[CELLS * CELLS];
        int corners = columns.remaining() / CORNER_BYTES;
        int[] low = new int[2], high = new int[2];
        for (int c = 0; c + 2 < corners; c += 3) {
            for (int axis = 0; axis < 2; axis++) {
                low[axis] = CELLS - 1;
                high[axis] = 0;
                for (int k = c; k < c + 3; k++) {
                    int cell = (columns.getShort(((2 + axis) * corners + k) * 2) & 0xFFFF) * CELLS >> 16;
                    low[axis] = Math.min(low[axis], cell);
                    high[axis] = Math.max(high[axis], cell);
                }
            }
            for (int y = low[1]; y <= high[1]; y++) for (int x = low[0]; x <= high[0]; x++) used[y * CELLS + x] = true;
        }
        return used;
    }

    static void paint(Job job) throws IOException {
        leavingNoTrace(() -> {
            Mesh mesh = mesh(job.mesh);
            for (Paint paint : job.paints) if (paint.map != null) mesh(paint.map);
            GL11.glEnable(GL11.GL_BLEND);
            boolean dirty = cover(job.dirtPicture, job.dirt, 1), bloody = cover(job.bloodPicture, job.blood, 0);
            onto(job);
            if (dirty) stain(mesh, job, 1, job.dirtPicture, null);
            if (bloody) stain(mesh, job, 0, job.bloodPicture, null);
            for (Paint paint : job.paints) stain(paint.map == null ? mesh : mesh(paint.map), job, 2, paint.picture, paint);
        });
    }

    /** Draws a garment's picture larger, with clean edges. Texture ids; size: of the target; underCoat: what a coat hides of the skirt panels, or null. */
    static void cloth(int from, int skin, int target, int size, byte[] underCoat) throws IOException {
        leavingNoTrace(() -> {
            if (underCoat != null) fill(underCoat);
            GL30.glBindFramebuffer(GL30.GL_FRAMEBUFFER, frame);
            GL30.glFramebufferRenderbuffer(GL30.GL_FRAMEBUFFER, GL30.GL_DEPTH_STENCIL_ATTACHMENT, GL30.GL_RENDERBUFFER, 0);
            GL30.glFramebufferTexture2D(GL30.GL_FRAMEBUFFER, GL30.GL_COLOR_ATTACHMENT0, GL11.GL_TEXTURE_2D, target, 0);
            GL11.glDrawBuffer(GL30.GL_COLOR_ATTACHMENT0);
            GL11.glViewport(0, 0, size, size);
            GL11.glColorMask(true, true, true, true);
            GL11.glDisable(GL11.GL_BLEND);
            GL20.glUseProgram(clothProgram);
            GL30.glBindVertexArray(emptyVao);
            bind(0, from);
            bind(1, skin);
            bind(2, underCoat == null ? 0 : hidden);
            set(clothProgram, "uSize", size);
            GL11.glDrawArrays(GL11.GL_TRIANGLES, 0, 3);
        });
    }

    private static void fill(byte[] underCoat) {
        GL13.glActiveTexture(GL13.GL_TEXTURE0);
        if (hidden == 0) hidden = GL11.glGenTextures();
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, hidden);
        ByteBuffer pixels = BufferUtils.createByteBuffer(underCoat.length).put(underCoat).flip();
        GL11.glTexImage2D(GL11.GL_TEXTURE_2D, 0, GL30.GL_R8, SkirtPanels.SIZE, SkirtPanels.SIZE, 0, GL11.GL_RED, GL11.GL_UNSIGNED_BYTE, pixels);
        for (int filter : new int[] {GL11.GL_TEXTURE_MIN_FILTER, GL11.GL_TEXTURE_MAG_FILTER}) GL11.glTexParameteri(GL11.GL_TEXTURE_2D, filter, GL11.GL_LINEAR);
    }

    private interface Work {
        void run() throws IOException;
    }

    private static void leavingNoTrace(Work work) throws IOException {
        int program = GL11.glGetInteger(GL20.GL_CURRENT_PROGRAM), vao = GL11.glGetInteger(GL30.GL_VERTEX_ARRAY_BINDING);
        int buffer = GL11.glGetInteger(GL15.GL_ARRAY_BUFFER_BINDING);
        int draw = GL11.glGetInteger(GL30.GL_DRAW_FRAMEBUFFER_BINDING), read = GL11.glGetInteger(GL30.GL_READ_FRAMEBUFFER_BINDING);
        int active = GL11.glGetInteger(GL13.GL_ACTIVE_TEXTURE);
        GL11.glPushAttrib(GL11.GL_ALL_ATTRIB_BITS);
        try {
            prepare();
            for (int off : new int[] {GL11.GL_DEPTH_TEST, GL11.GL_SCISSOR_TEST, GL11.GL_CULL_FACE, GL11.GL_ALPHA_TEST, GL11.GL_STENCIL_TEST}) GL11.glDisable(off);
            GL11.glPolygonMode(GL11.GL_FRONT_AND_BACK, GL11.GL_FILL);
            work.run();
            GL30.glFramebufferTexture2D(GL30.GL_FRAMEBUFFER, GL30.GL_COLOR_ATTACHMENT0, GL11.GL_TEXTURE_2D, 0, 0);
        } finally {
            GL30.glBindFramebuffer(GL30.GL_DRAW_FRAMEBUFFER, draw);
            GL30.glBindFramebuffer(GL30.GL_READ_FRAMEBUFFER, read);
            GL30.glBindVertexArray(vao);
            GL15.glBindBuffer(GL15.GL_ARRAY_BUFFER, buffer);
            GL20.glUseProgram(program);
            GL11.glPopAttrib();
            GL13.glActiveTexture(active);
        }
    }

    /** Joins all parts into one picture of how much lies where: blood in red, dirt in green. */
    private static boolean cover(int picture, List<Part> parts, int channel) {
        if (picture == 0 || parts.isEmpty()) return false;
        GL13.glActiveTexture(GL13.GL_TEXTURE0);
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, picture);
        int size = Math.clamp(GL11.glGetTexLevelParameteri(GL11.GL_TEXTURE_2D, 0, GL11.GL_TEXTURE_WIDTH), SMALLEST_COVER, LARGEST_COVER);
        if (size > coverSize) {
            GL11.glBindTexture(GL11.GL_TEXTURE_2D, cover);
            GL11.glTexImage2D(GL11.GL_TEXTURE_2D, 0, GL30.GL_RG16, size, size, 0, GL30.GL_RG, GL11.GL_UNSIGNED_BYTE, (ByteBuffer) null);
            plain();
            coverSize = size;
        }
        GL30.glBindFramebuffer(GL30.GL_FRAMEBUFFER, frame);
        GL30.glFramebufferRenderbuffer(GL30.GL_FRAMEBUFFER, GL30.GL_DEPTH_STENCIL_ATTACHMENT, GL30.GL_RENDERBUFFER, 0);
        GL30.glFramebufferTexture2D(GL30.GL_FRAMEBUFFER, GL30.GL_COLOR_ATTACHMENT0, GL11.GL_TEXTURE_2D, cover, 0);
        GL11.glDrawBuffer(GL30.GL_COLOR_ATTACHMENT0);
        GL11.glViewport(0, 0, coverSize, coverSize);
        GL11.glColorMask(channel == 0, channel == 1, false, false);
        GL11.glClearColor(0, 0, 0, 0);
        GL11.glClear(GL11.GL_COLOR_BUFFER_BIT);
        GL14.glBlendEquation(GL14.GL_MAX);
        GL20.glUseProgram(coverProgram);
        GL30.glBindVertexArray(emptyVao);
        set(coverProgram, "uSize", coverSize);
        for (Part part : parts) {
            bind(0, picture);
            bind(1, part.mask);
            set(coverProgram, "uAmount", part.amount);
            GL11.glDrawArrays(GL11.GL_TRIANGLES, 0, 3);
        }
        GL14.glBlendEquation(GL14.GL_FUNC_ADD);
        return true;
    }

    private static void onto(Job job) {
        if (job.size > stencilSize) {
            GL30.glBindRenderbuffer(GL30.GL_RENDERBUFFER, stencil);
            GL30.glRenderbufferStorage(GL30.GL_RENDERBUFFER, GL30.GL_DEPTH24_STENCIL8, job.size, job.size);
            GL30.glBindRenderbuffer(GL30.GL_RENDERBUFFER, 0);
            stencilSize = job.size;
        }
        GL30.glBindFramebuffer(GL30.GL_FRAMEBUFFER, frame);
        GL30.glFramebufferTexture2D(GL30.GL_FRAMEBUFFER, GL30.GL_COLOR_ATTACHMENT0, GL11.GL_TEXTURE_2D, job.target, 0);
        GL30.glFramebufferRenderbuffer(GL30.GL_FRAMEBUFFER, GL30.GL_DEPTH_STENCIL_ATTACHMENT, GL30.GL_RENDERBUFFER, stencil);
        GL11.glDrawBuffer(GL30.GL_COLOR_ATTACHMENT0);
        GL11.glViewport(0, 0, job.size, job.size);
        GL11.glColorMask(true, true, true, false);
        GL14.glBlendFuncSeparate(GL11.GL_ONE, GL11.GL_ONE_MINUS_SRC_ALPHA, GL11.GL_ZERO, GL11.GL_ONE);
        GL11.glEnable(GL11.GL_STENCIL_TEST);
        GL11.glStencilMask(0xFF);
        GL11.glStencilFunc(GL11.GL_EQUAL, 0, 0xFF);
        GL11.glStencilOp(GL11.GL_KEEP, GL11.GL_KEEP, GL11.GL_INCR);
    }

    /** Each texel is painted once. The shifted rounds only fill the rim outside the triangles, so no clean line shows along a seam. */
    private static void stain(Mesh mesh, Job job, int kind, int picture, Paint paint) {
        GL11.glClearStencil(0);
        GL11.glClear(GL11.GL_STENCIL_BUFFER_BIT);
        GL20.glUseProgram(stainProgram);
        bind(0, picture);
        bind(1, cover);
        bind(2, job.clean);
        set(stainProgram, "uKind", kind);
        set(stainProgram, "uTexel", 1f / job.size);
        if (paint != null) {
            GL20.glUniform3f(GL20.glGetUniformLocation(stainProgram, "uTint"), paint.red, paint.green, paint.blue);
            set(stainProgram, "uHue", paint.hue);
            set(stainProgram, "uEdge", paint.edge.ordinal());
        }
        GL30.glBindVertexArray(mesh.vao);
        int shift = GL20.glGetUniformLocation(stainProgram, "uShift");
        for (int[] edge : EDGES) {
            GL20.glUniform2f(shift, 3f * edge[0] / job.size, 3f * edge[1] / job.size);
            GL11.glDrawArrays(GL11.GL_TRIANGLES, 0, mesh.corners);
        }
    }

    private static void bind(int unit, int texture) {
        GL13.glActiveTexture(GL13.GL_TEXTURE0 + unit);
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, texture);
    }

    private static void set(int program, String name, int value) {
        GL20.glUniform1i(GL20.glGetUniformLocation(program, name), value);
    }

    private static void set(int program, String name, float value) {
        GL20.glUniform1f(GL20.glGetUniformLocation(program, name), value);
    }

    private static void plain() {
        GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL11.GL_TEXTURE_MIN_FILTER, GL11.GL_LINEAR);
        GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL11.GL_TEXTURE_MAG_FILTER, GL11.GL_LINEAR);
        GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL11.GL_TEXTURE_WRAP_S, GL12.GL_CLAMP_TO_EDGE);
        GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL11.GL_TEXTURE_WRAP_T, GL12.GL_CLAMP_TO_EDGE);
    }

    private static void prepare() {
        if (stainProgram != 0) return;
        coverProgram = program(StainShaders.WHOLE, StainShaders.COVER, "uPicture", "uMask");
        clothProgram = program(StainShaders.WHOLE, StainShaders.CLOTH, "uPicture", "uSkin", "uUnderCoat");
        frame = GL30.glGenFramebuffers();
        stencil = GL30.glGenRenderbuffers();
        cover = GL11.glGenTextures();
        emptyVao = GL30.glGenVertexArrays();
        stainProgram = program(StainShaders.UNFOLDED, StainShaders.STAIN, "uPicture", "uCover", "uClean");
    }

    private static int program(String vertex, String fragment, String... samplers) {
        int program = GL20.glCreateProgram();
        for (int k = 0; k < 2; k++) {
            int shader = GL20.glCreateShader(k == 0 ? GL20.GL_VERTEX_SHADER : GL20.GL_FRAGMENT_SHADER);
            GL20.glShaderSource(shader, k == 0 ? vertex : fragment);
            GL20.glCompileShader(shader);
            if (GL20.glGetShaderi(shader, GL20.GL_COMPILE_STATUS) == 0) throw new IllegalStateException(GL20.glGetShaderInfoLog(shader));
            GL20.glAttachShader(program, shader);
            GL20.glDeleteShader(shader);
        }
        GL20.glLinkProgram(program);
        if (GL20.glGetProgrami(program, GL20.GL_LINK_STATUS) == 0) throw new IllegalStateException(GL20.glGetProgramInfoLog(program));
        GL20.glUseProgram(program);
        for (int unit = 0; unit < samplers.length; unit++) set(program, samplers[unit], unit);
        return program;
    }

    /** Seven columns of two bytes for each corner: place in our picture, place in the game's layout, place in space in 0.1 mm. */
    private static ByteBuffer columns(File file) throws IOException {
        try (DataInputStream in = new DataInputStream(new GZIPInputStream(new BufferedInputStream(Files.newInputStream(file.toPath()))))) {
            if (Integer.reverseBytes(in.readInt()) != MAGIC) throw new IOException("not a paint map: " + file);
            int size = Integer.reverseBytes(in.readInt()) * CORNER_BYTES;
            byte[] columns = in.readNBytes(size);
            if (columns.length != size) throw new IOException("cut short: " + file);
            return ByteBuffer.wrap(columns).order(ByteOrder.LITTLE_ENDIAN);
        }
    }

    private static Mesh mesh(File file) throws IOException {
        Mesh mesh = meshes.get(file);
        if (mesh == null) meshes.put(file, mesh = load(file));
        return mesh;
    }

    private static Mesh load(File file) throws IOException {
        ByteBuffer from = columns(file);
        int corners = from.remaining() / CORNER_BYTES;
        ByteBuffer rows = BufferUtils.createByteBuffer(corners * 16);
        for (int c = 0; c < corners; c++) {
            for (int k = 0; k < 7; k++) rows.putShort(c * 16 + k * 2, from.getShort((k * corners + c) * 2));
        }
        int vao = GL30.glGenVertexArrays();
        GL30.glBindVertexArray(vao);
        GL15.glBindBuffer(GL15.GL_ARRAY_BUFFER, GL15.glGenBuffers());
        GL15.glBufferData(GL15.GL_ARRAY_BUFFER, rows, GL15.GL_STATIC_DRAW);
        GL20.glVertexAttribPointer(0, 2, GL11.GL_UNSIGNED_SHORT, true, 16, 0L);
        GL20.glVertexAttribPointer(1, 2, GL11.GL_UNSIGNED_SHORT, true, 16, 4L);
        GL20.glVertexAttribPointer(2, 3, GL11.GL_SHORT, false, 16, 8L);
        for (int k = 0; k < 3; k++) GL20.glEnableVertexAttribArray(k);
        return new Mesh(vao, corners);
    }
}
