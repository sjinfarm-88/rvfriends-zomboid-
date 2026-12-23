package rvfriends.normals;

import java.nio.ByteBuffer;
import org.lwjgl.opengl.GL11;
import org.lwjgl.opengl.GL12;
import org.lwjgl.opengl.GL13;
import org.lwjgl.opengl.GL15;
import org.lwjgl.opengl.GL20;
import org.lwjgl.opengl.GL21;
import org.lwjgl.opengl.GL30;
import org.lwjgl.opengl.GL33;
import org.lwjgl.opengl.GL42;
import org.lwjgl.opengl.GL43;

/**
 * Draws a picture's smaller copies on the graphics card. The driver's own way would mix the empty space between a picture's
 * parts into them, which shows as dotted seams on clothes from a distance.
 */
final class Shrinker {
    static final int DXT5 = 0x83F3;
    /** How the picture was once handed over: as the game does it, or ready packed. The copies must be handed over in the same way. */
    private static final int[] ASKED_PACKED = {GL13.GL_COMPRESSED_RGBA, DXT5}, ASKED_PLAIN = {GL11.GL_RGBA};
    private static final int WORK = 0, GROUP = 8, PICTURE = GL11.GL_TEXTURE_2D;
    private static final int[] UNPACKING = {GL11.GL_UNPACK_ALIGNMENT, GL11.GL_UNPACK_ROW_LENGTH, GL11.GL_UNPACK_SKIP_ROWS, GL11.GL_UNPACK_SKIP_PIXELS};

    private static final String HEAD = """
            #version 430
            layout(local_size_x = 8, local_size_y = 8) in;
            layout(std430, binding = 0) buffer Work { uint work[]; };
            uniform int uFrom, uTo;
            uniform ivec2 uSize;
            """;

    private static final String HALVE = HEAD + """
            uniform sampler2D uPicture;
            uniform ivec2 uFromSize;
            vec4 texel(ivec2 at) {
              at = clamp(at, ivec2(0), uFromSize - 1);
              return uFrom < 0 ? texelFetch(uPicture, at, 0) : unpackUnorm4x8(work[uFrom + at.y * uFromSize.x + at.x]);
            }
            void main() {
              ivec2 to = ivec2(gl_GlobalInvocationID.xy);
              if (any(greaterThanEqual(to, uSize))) return;
              vec4 solid = vec4(0.0);
              vec3 any = vec3(0.0);
              float opaque = 0.0;
              for (int y = 0; y < 2; y++) for (int x = 0; x < 2; x++) {
                vec4 t = texel(to * 2 + ivec2(x, y));
                solid += vec4(t.rgb * t.a, t.a);
                any += t.rgb / 4.0;
                opaque = max(opaque, t.a);
              }
              if (solid.a == 0.0) for (int y = -1; y < 3; y++) for (int x = -1; x < 3; x++) {
                vec4 t = texel(to * 2 + ivec2(x, y));
                solid += vec4(t.rgb * t.a, t.a);
              }
              vec3 colour = solid.a > 0.0 ? solid.rgb / solid.a : any;
              work[uTo + to.y * uSize.x + to.x] = packUnorm4x8(vec4(colour, opaque));
            }
            """;

    /** Into the graphics card's own 4 by 4 blocks (DXT5). */
    private static final String PACK = HEAD + """
            vec4 texel(ivec2 at) {
              at = min(at, uSize - 1);
              return unpackUnorm4x8(work[uFrom + at.y * uSize.x + at.x]);
            }
            uint rgb565(vec3 c) {
              uvec3 q = uvec3(round(clamp(c, 0.0, 1.0) * vec3(31.0, 63.0, 31.0)));
              return q.r << 11 | q.g << 5 | q.b;
            }
            vec3 from565(uint c) {
              return vec3(c >> 11, c >> 5 & 63u, c & 31u) / vec3(31.0, 63.0, 31.0);
            }
            void main() {
              ivec2 block = ivec2(gl_GlobalInvocationID.xy), blocks = (uSize + 3) / 4;
              if (any(greaterThanEqual(block, blocks))) return;
              vec4 t[16];
              vec3 low = vec3(1.0), high = vec3(0.0), mean = vec3(0.0);
              float least = 1.0, most = 0.0, solid = 0.0;
              for (int i = 0; i < 16; i++) {
                t[i] = texel(block * 4 + ivec2(i & 3, i >> 2));
                least = min(least, t[i].a);
                most = max(most, t[i].a);
              }
              for (int i = 0; i < 16; i++) if (t[i].a > 0.0 || most == 0.0) {
                low = min(low, t[i].rgb);
                high = max(high, t[i].rgb);
                mean += t[i].rgb;
                solid += 1.0;
              }
              mean /= solid;
              vec2 slope = vec2(0.0);
              for (int i = 0; i < 16; i++) if (t[i].a > 0.0 || most == 0.0) slope += (t[i].rb - mean.rb) * (t[i].g - mean.g);
              vec3 a = high, b = low;
              if (slope.x < 0.0) { a.r = low.r; b.r = high.r; }
              if (slope.y < 0.0) { a.b = low.b; b.b = high.b; }
              vec3 inset = (a - b) / 16.0;
              uint ca = rgb565(a - inset), cb = rgb565(b + inset);
              a = from565(ca);
              vec3 way = from565(cb) - a;
              float span = dot(way, way);
              uint colours = 0u, first = uint(round(most * 255.0)), last = uint(round(least * 255.0));
              uvec2 alphas = uvec2(0u);
              for (int i = 0; i < 16; i++) {
                uint c = span == 0.0 ? 0u : uint(round(clamp(dot(t[i].rgb - a, way) / span, 0.0, 1.0) * 3.0));
                colours |= (c == 0u ? 0u : c == 3u ? 1u : c + 1u) << 2 * i;
                uint k = first == last ? 0u : uint(round((most - t[i].a) / (most - least) * 7.0));
                k = k == 0u ? 0u : k == 7u ? 1u : k + 1u;
                int bit = 16 + 3 * i;
                if (bit < 32) alphas.x |= k << bit;
                if (bit > 29 && bit < 32) alphas.y |= k >> 32 - bit;
                if (bit >= 32) alphas.y |= k << bit - 32;
              }
              int at = uTo + (block.y * blocks.x + block.x) * 4;
              work[at] = first | last << 8 | alphas.x;
              work[at + 1] = alphas.y;
              work[at + 2] = ca | cb << 16;
              work[at + 3] = colours;
            }
            """;

    private final int[] corners = new int[3];
    /** Some drivers only take whole pixels for a picture whose packing was left to them, as the game does. */
    private boolean packsItself;
    int lastFormat;
    /** Reads only the picture itself. Without it, a picture whose copies are still to come reads as black. */
    private int exact;
    private int halve, pack, buffer, room;

    /** The picture is bound to the active texture unit. False when its kind is one we cannot write. */
    boolean shrink(int copies) {
        lastFormat = level(0, GL11.GL_TEXTURE_INTERNAL_FORMAT);
        int width = level(0, GL11.GL_TEXTURE_WIDTH), height = level(0, GL11.GL_TEXTURE_HEIGHT);
        boolean packed = lastFormat == DXT5;
        if (!packed && lastFormat != GL11.GL_RGBA8 && lastFormat != GL11.GL_RGBA || width % (1 << copies) != 0 || height % (1 << copies) != 0) {
            return false;
        }
        if (halve == 0) {
            halve = program(HALVE);
            pack = program(PACK);
            exact = GL33.glGenSamplers();
            GL33.glSamplerParameteri(exact, GL11.GL_TEXTURE_MIN_FILTER, GL11.GL_NEAREST);
        }
        int unit = GL11.glGetInteger(GL13.GL_ACTIVE_TEXTURE) - GL13.GL_TEXTURE0;
        int program = GL11.glGetInteger(GL20.GL_CURRENT_PROGRAM), sampler = GL11.glGetInteger(GL33.GL_SAMPLER_BINDING);
        int general = GL11.glGetInteger(GL43.GL_SHADER_STORAGE_BUFFER_BINDING), source = GL11.glGetInteger(GL21.GL_PIXEL_UNPACK_BUFFER_BINDING);
        int place = GL30.glGetIntegeri(GL43.GL_SHADER_STORAGE_BUFFER_BINDING, WORK);
        long start = GL43.glGetInteger64i(GL43.GL_SHADER_STORAGE_BUFFER_START, WORK), size = GL43.glGetInteger64i(GL43.GL_SHADER_STORAGE_BUFFER_SIZE, WORK);
        int[] unpacking = new int[UNPACKING.length];
        for (int i = 0; i < unpacking.length; i++) {
            unpacking[i] = GL11.glGetInteger(UNPACKING[i]);
            GL11.glPixelStorei(UNPACKING[i], i == 0 ? 4 : 0);
        }
        GL33.glBindSampler(unit, exact);
        makeRoom(width * height);
        GL30.glBindBufferBase(GL43.GL_SHADER_STORAGE_BUFFER, WORK, buffer);
        boolean whole = false;
        for (int asked : packed ? ASKED_PACKED : ASKED_PLAIN) {
            write(unit, copies, width, height, packed, asked);
            whole = fitsTogether(asked);
            if (whole) {
                break;
            }
        }
        for (int i = 0; i < unpacking.length; i++) {
            GL11.glPixelStorei(UNPACKING[i], unpacking[i]);
        }
        GL15.glBindBuffer(GL21.GL_PIXEL_UNPACK_BUFFER, source);
        if (place != 0 && size > 0) {
            GL30.glBindBufferRange(GL43.GL_SHADER_STORAGE_BUFFER, WORK, place, start, size);
        } else {
            GL30.glBindBufferBase(GL43.GL_SHADER_STORAGE_BUFFER, WORK, place);
        }
        GL15.glBindBuffer(GL43.GL_SHADER_STORAGE_BUFFER, general);
        GL33.glBindSampler(unit, sampler);
        GL20.glUseProgram(program);
        return whole;
    }

    private void write(int unit, int copies, int width, int height, boolean packed, int asked) {
        int from = -1, to = 0;
        boolean blocks = packed && !(asked != DXT5 && packsItself);
        for (int copy = 1; copy <= copies; copy++) {
            int w = width >> copy, h = height >> copy;
            GL15.glBindBuffer(GL21.GL_PIXEL_UNPACK_BUFFER, 0);
            GL11.glTexImage2D(PICTURE, copy, asked, w, h, 0, GL11.GL_RGBA, GL11.GL_UNSIGNED_BYTE, (ByteBuffer) null);
            GL20.glUseProgram(halve);
            GL20.glUniform1i(GL20.glGetUniformLocation(halve, "uPicture"), unit);
            GL20.glUniform2i(GL20.glGetUniformLocation(halve, "uFromSize"), w * 2, h * 2);
            run(halve, from, to, w, h, w, h);
            int next = to + w * h;
            if (blocks) {
                GL20.glUseProgram(pack);
                run(pack, to, next, w, h, (w + 3) / 4, (h + 3) / 4);
            }
            GL42.glMemoryBarrier(GL42.GL_PIXEL_BUFFER_BARRIER_BIT);
            GL15.glBindBuffer(GL21.GL_PIXEL_UNPACK_BUFFER, buffer);
            if (blocks) {
                GL13.glCompressedTexSubImage2D(PICTURE, copy, 0, 0, w, h, DXT5, (w + 3) / 4 * ((h + 3) / 4) * 16, next * 4L);
                packsItself |= GL11.glGetError() != GL11.GL_NO_ERROR;
                blocks = !packsItself || asked == DXT5;
            }
            if (!blocks) {
                GL11.glTexSubImage2D(PICTURE, copy, 0, 0, w, h, GL11.GL_RGBA, GL11.GL_UNSIGNED_BYTE, to * 4L);
            }
            from = to;
            to = next + w * h / 4;
        }
    }

    /** A picture whose copies are not of its own exact kind would be drawn black. Copying a corner of it fails then, which does no harm. */
    private boolean fitsTogether(int asked) {
        int id = GL11.glGetInteger(GL11.GL_TEXTURE_BINDING_2D), kind = asked == DXT5 ? 2 : asked == GL13.GL_COMPRESSED_RGBA ? 1 : 0;
        if (corners[kind] == 0) {
            corners[kind] = GL11.glGenTextures();
            GL11.glBindTexture(PICTURE, corners[kind]);
            GL11.glTexImage2D(PICTURE, 0, asked, 4, 4, 0, GL11.GL_RGBA, GL11.GL_UNSIGNED_BYTE, (ByteBuffer) null);
            GL11.glTexParameteri(PICTURE, GL12.GL_TEXTURE_MAX_LEVEL, 0);
            GL11.glBindTexture(PICTURE, id);
        }
        int filter = GL11.glGetTexParameteri(PICTURE, GL11.GL_TEXTURE_MIN_FILTER);
        GL11.glTexParameteri(PICTURE, GL11.GL_TEXTURE_MIN_FILTER, GL11.GL_LINEAR_MIPMAP_LINEAR);
        GL43.glCopyImageSubData(id, PICTURE, 1, 0, 0, 0, corners[kind], PICTURE, 0, 0, 0, 0, 4, 4, 1);
        GL11.glTexParameteri(PICTURE, GL11.GL_TEXTURE_MIN_FILTER, filter);
        return GL11.glGetError() == GL11.GL_NO_ERROR;
    }

    private static void run(int program, int from, int to, int width, int height, int across, int down) {
        GL20.glUniform1i(GL20.glGetUniformLocation(program, "uFrom"), from);
        GL20.glUniform1i(GL20.glGetUniformLocation(program, "uTo"), to);
        GL20.glUniform2i(GL20.glGetUniformLocation(program, "uSize"), width, height);
        GL43.glDispatchCompute((across + GROUP - 1) / GROUP, (down + GROUP - 1) / GROUP, 1);
        GL42.glMemoryBarrier(GL43.GL_SHADER_STORAGE_BARRIER_BIT);
    }

    /** All copies take a third of the picture's texels, and their blocks a quarter of that on top. */
    private void makeRoom(int texels) {
        if (texels <= room) {
            return;
        }
        room = texels;
        if (buffer == 0) {
            buffer = GL15.glGenBuffers();
        }
        GL15.glBindBuffer(GL43.GL_SHADER_STORAGE_BUFFER, buffer);
        GL15.glBufferData(GL43.GL_SHADER_STORAGE_BUFFER, texels / 2 * 4L, GL15.GL_DYNAMIC_COPY);
    }

    private static int level(int level, int what) {
        return GL11.glGetTexLevelParameteri(PICTURE, level, what);
    }

    private static int program(String source) {
        int shader = GL20.glCreateShader(GL43.GL_COMPUTE_SHADER), program = GL20.glCreateProgram();
        GL20.glShaderSource(shader, source);
        GL20.glCompileShader(shader);
        GL20.glAttachShader(program, shader);
        GL20.glLinkProgram(program);
        if (GL20.glGetProgrami(program, GL20.GL_LINK_STATUS) == 0) {
            throw new IllegalStateException("the graphics driver refuses it: " + GL20.glGetShaderInfoLog(shader) + GL20.glGetProgramInfoLog(program));
        }
        GL20.glDeleteShader(shader);
        return program;
    }
}
