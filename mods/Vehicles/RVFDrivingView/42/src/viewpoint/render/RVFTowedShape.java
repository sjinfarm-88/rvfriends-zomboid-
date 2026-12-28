package viewpoint.render;

import org.joml.Matrix4f;
import org.lwjgl.opengl.GL11;
import org.lwjgl.opengl.GL30;
import org.lwjgl.opengl.GL45;

import viewpoint.platform.GlProgram;
import zombie.core.skinnedmodel.model.ModelMesh;

/** Forced by Viewpoint: its models, its depth picture and its frame's matrices are open to classes of this package only. */
public final class RVFTowedShape {
    public interface Models {
        void take(ModelMesh mesh, Matrix4f placed);
    }

    private static final Matrix4f placed = new Matrix4f();
    private static int[] onlyMarked = {}, fromBothSides = {};

    public static boolean isInPicture(int mark) {
        ModelDraws drawn = WorldRenderer.models.draws();
        for (int i = 0; i < drawn.count; i++) if ((drawn.flags[i] & mark) != 0) return true;
        return false;
    }

    public static void draw(FrameContext frame, int mark) {
        ModelDraws drawn = WorldRenderer.models.draws();
        int[] flags = drawn.flags, cull = drawn.cull;
        boolean targeted = drawn.targeted;
        if (onlyMarked.length < flags.length) {
            onlyMarked = new int[flags.length];
            fromBothSides = new int[flags.length];
        }
        for (int i = 0; i < drawn.count; i++)
            onlyMarked[i] = (flags[i] & mark) == 0 ? 0 : ModelDraws.COLOUR | ModelDraws.TARGET;
        drawn.flags = onlyMarked;
        drawn.cull = fromBothSides;
        drawn.targeted = true;
        try {
            WorldRenderer.models.targets(frame);
        } finally {
            drawn.flags = flags;
            drawn.cull = cull;
            drawn.targeted = targeted;
        }
    }

    public static void models(int mark, Models models) {
        ModelDraws drawn = WorldRenderer.models.draws();
        for (int i = 0; i < drawn.count; i++) {
            if ((drawn.flags[i] & mark) != 0 && drawn.meshes[i] != null)
                models.take(drawn.meshes[i], placed.set(drawn.values, i * ModelDraws.VALUES));
        }
    }

    public static float[] triangles(ModelMesh mesh) {
        ModelMeshes.Source source = ModelMeshes.source(mesh);
        if (source == null) return new float[0];
        float[] vertices = new float[(int) (ModelMeshes.size(source.vbo()) / Float.BYTES)];
        int[] order = new int[source.elements()];
        GL45.glGetNamedBufferSubData(source.vbo(), 0, vertices);
        GL45.glGetNamedBufferSubData(source.ebo(), 0, order);
        int stride = source.stride() / Float.BYTES, position = source.position() / Float.BYTES;
        float[] triangles = new float[order.length * 3];
        for (int i = 0; i < order.length; i++) System.arraycopy(vertices, order[i] * stride + position, triangles, i * 3, 3);
        return triangles;
    }

    public static Matrix4f pictureToScene(FrameContext frame) {
        return frame.invPlainViewProjection;
    }

    public static int sceneDepth() {
        return WorldRenderer.targets.depth;
    }

    public static int[] place(FrameContext frame) {
        return frame.viewport;
    }

    public static void bindPicture(FrameContext frame) {
        GL30.glBindFramebuffer(GL30.GL_DRAW_FRAMEBUFFER, frame.outputDrawFbo);
        GL30.glBindFramebuffer(GL30.GL_READ_FRAMEBUFFER, frame.outputReadFbo);
        GL11.glViewport(frame.viewport[0], frame.viewport[1], frame.viewport[2], frame.viewport[3]);
    }

    public static void bend(FrameContext frame, GlProgram program) {
        frame.panini.uniforms(program);
    }

    private RVFTowedShape() {}
}
