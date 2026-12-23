package rvfriends.aim;

import java.lang.invoke.MethodHandles;
import java.lang.invoke.VarHandle;
import java.util.Locale;

import org.joml.Matrix4f;
import org.joml.Vector3f;
import org.joml.Vector4f;
import org.lwjgl.opengl.GL11;
import org.lwjgl.opengl.GL14;
import org.lwjgl.opengl.GL20;
import org.lwjgl.opengl.GL30;

import viewpoint.render.FrameContext;

/** The dot of a red dot sight. It is drawn over the finished frame, as far away as the target, and only where the tube lets the eye see it.
 *  Runs on the thread that draws. */
final class Dot {
    static final double REAL_SIZE = Math.toRadians(4 / 60.0);
    static final float FEWEST_PIXELS = 6, OF_ROWS = 1440;
    private static final VarHandle FBO, VIEWPORT, UNJITTERED;

    static {
        try {
            MethodHandles.Lookup frame = MethodHandles.privateLookupIn(FrameContext.class, MethodHandles.lookup());
            FBO = frame.findVarHandle(FrameContext.class, "outputDrawFbo", int.class);
            VIEWPORT = frame.findVarHandle(FrameContext.class, "viewport", int[].class);
            UNJITTERED = frame.findVarHandle(FrameContext.class, "plainViewProjection", Matrix4f.class);
        } catch (ReflectiveOperationException problem) {
            throw new ExceptionInInitializerError(problem);
        }
    }

    private static final String VERTEX = """
        #version 330
        uniform vec3 uDot;
        uniform vec2 uSize;
        out vec2 vAt;
        void main() {
            vec2 corner = vec2(gl_VertexID & 1, gl_VertexID >> 1) * 2.0 - 1.0;
            vAt = uDot.xy + corner * (uDot.z + 1.5);
            gl_Position = vec4(vAt / uSize * 2.0 - 1.0, 0.0, 1.0);
        }
        """;
    private static final String FRAGMENT = """
        #version 330
        uniform vec3 uDot;
        uniform vec3 uRear;
        uniform vec3 uFront;
        in vec2 vAt;
        out vec4 colour;
        float within(vec3 circle) {
            return clamp(circle.z - distance(vAt, circle.xy) + 0.5, 0.0, 1.0);
        }
        void main() {
            float middle = clamp(1.0 - distance(vAt, uDot.xy) / uDot.z, 0.0, 1.0);
            colour = vec4(1.0, 0.10 + 0.25 * middle, 0.06 + 0.15 * middle, within(uDot) * within(uRear) * within(uFront));
        }
        """;

    private static final Vector3f way = new Vector3f(), rear = new Vector3f(), front = new Vector3f();
    private static float opening;
    private static boolean wanted, told;
    private static int program, array, uDot, uSize, uRear, uFront;
    private static final Vector4f clip = new Vector4f();
    private static final float[] at = new float[2], dot = new float[3], first = new float[3], last = new float[3];

    /** For the frame being drawn: where the dot lies, and the two ends of the tube as seen from the eye. */
    static void show(Vector3f direction, Vector3f toRear, Vector3f toFront, float openingRadius) {
        way.set(direction);
        rear.set(toRear);
        front.set(toFront);
        opening = openingRadius;
        wanted = true;
    }

    static void hide() {
        wanted = told = false;
    }

    static boolean wanted() {
        return wanted;
    }

    static void draw(FrameContext frame) {
        if (!wanted) return;
        wanted = false;
        int[] viewport = (int[]) VIEWPORT.get(frame);
        if (!place(frame, (Matrix4f) UNJITTERED.get(frame), viewport[2], viewport[3])) return;
        if (!told && Aim.raised() >= 1 && Settings.LOG.get()) {
            told = true;
            Aim.say(String.format(Locale.ROOT, "red dot at %.1f %.1f of %d x %d, %.1f pixels wide, rear opening %.0f pixels wide",
                dot[0], dot[1], viewport[2], viewport[3], 2 * dot[2], 2 * first[2]));
        }
        int oldProgram = GL11.glGetInteger(GL20.GL_CURRENT_PROGRAM), oldArray = GL11.glGetInteger(GL30.GL_VERTEX_ARRAY_BINDING);
        int oldTarget = GL11.glGetInteger(GL30.GL_DRAW_FRAMEBUFFER_BINDING);
        GL11.glPushAttrib(GL11.GL_ENABLE_BIT | GL11.GL_COLOR_BUFFER_BIT | GL11.GL_VIEWPORT_BIT | GL11.GL_DEPTH_BUFFER_BIT);
        try {
            if (program == 0) make();
            GL30.glBindFramebuffer(GL30.GL_DRAW_FRAMEBUFFER, (int) FBO.get(frame));
            GL11.glViewport(viewport[0], viewport[1], viewport[2], viewport[3]);
            GL11.glDisable(GL11.GL_DEPTH_TEST);
            GL11.glDisable(GL11.GL_CULL_FACE);
            GL11.glDisable(GL11.GL_SCISSOR_TEST);
            GL11.glDisable(GL11.GL_STENCIL_TEST);
            GL11.glColorMask(true, true, true, true);
            GL11.glEnable(GL11.GL_BLEND);
            GL14.glBlendEquation(GL14.GL_FUNC_ADD);
            GL14.glBlendFuncSeparate(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA, GL11.GL_ZERO, GL11.GL_ONE);
            GL20.glUseProgram(program);
            GL30.glBindVertexArray(array);
            GL20.glUniform2f(uSize, viewport[2], viewport[3]);
            GL20.glUniform3fv(uDot, dot);
            GL20.glUniform3fv(uRear, first);
            GL20.glUniform3fv(uFront, last);
            GL11.glDrawArrays(GL11.GL_TRIANGLE_STRIP, 0, 4);
        } finally {
            GL11.glPopAttrib();
            GL30.glBindVertexArray(oldArray);
            GL20.glUseProgram(oldProgram);
            GL30.glBindFramebuffer(GL30.GL_DRAW_FRAMEBUFFER, oldTarget);
        }
    }

    private static boolean place(FrameContext frame, Matrix4f world, int wide, int high) {
        float rowsPerTangent = frame.scene.projection.m11() * high / 2 * frame.panini.centreScale();
        if (!spot(frame, world, way, wide, high, dot)) return false;
        dot[2] = radius(rowsPerTangent, high);
        if (!spot(frame, world, rear, wide, high, first) || !spot(frame, world, front, wide, high, last)) return false;
        first[2] = opening / rear.length() * rowsPerTangent;
        last[2] = opening / front.length() * rowsPerTangent;
        return true;
    }

    static float radius(float rowsPerTangent, int high) {
        return Math.max((float) Math.tan(REAL_SIZE / 2) * rowsPerTangent, FEWEST_PIXELS / 2 * high / OF_ROWS);
    }

    /** Where a direction from the eye shows on the screen, in pixels. */
    private static boolean spot(FrameContext frame, Matrix4f world, Vector3f direction, int wide, int high, float[] out) {
        world.transform(clip.set(direction, 0));
        if (!(clip.w > 0)) return false;
        frame.panini.toScreen(clip.x / clip.w, clip.y / clip.w, at);
        out[0] = (at[0] + 1) / 2 * wide;
        out[1] = (at[1] + 1) / 2 * high;
        return Float.isFinite(out[0] + out[1]);
    }

    private static void make() {
        int made = GL20.glCreateProgram();
        int vertex = shader(GL20.GL_VERTEX_SHADER, VERTEX), fragment = shader(GL20.GL_FRAGMENT_SHADER, FRAGMENT);
        GL20.glAttachShader(made, vertex);
        GL20.glAttachShader(made, fragment);
        GL20.glLinkProgram(made);
        GL20.glDeleteShader(vertex);
        GL20.glDeleteShader(fragment);
        if (GL20.glGetProgrami(made, GL20.GL_LINK_STATUS) == 0) throw new IllegalStateException(GL20.glGetProgramInfoLog(made));
        uDot = GL20.glGetUniformLocation(made, "uDot");
        uSize = GL20.glGetUniformLocation(made, "uSize");
        uRear = GL20.glGetUniformLocation(made, "uRear");
        uFront = GL20.glGetUniformLocation(made, "uFront");
        array = GL30.glGenVertexArrays();
        program = made;
    }

    private static int shader(int kind, String text) {
        int shader = GL20.glCreateShader(kind);
        GL20.glShaderSource(shader, text);
        GL20.glCompileShader(shader);
        if (GL20.glGetShaderi(shader, GL20.GL_COMPILE_STATUS) == 0) throw new IllegalStateException(GL20.glGetShaderInfoLog(shader));
        return shader;
    }

    private Dot() {}
}
