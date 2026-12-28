package rvfriends.drivingview;

import java.nio.FloatBuffer;
import java.util.List;
import java.util.Map;

import org.joml.Matrix4f;
import org.joml.Vector3f;
import org.lwjgl.BufferUtils;
import org.lwjgl.opengl.GL11;
import org.lwjgl.opengl.GL14;
import org.lwjgl.opengl.GL30;
import org.lwjgl.opengl.GL33;
import org.lwjgl.opengl.GL45;

import viewpoint.platform.Gl;
import viewpoint.platform.GlProgram;
import viewpoint.render.FrameContext;
import viewpoint.render.RVFTowedShape;

final class Glass {
    static final int MARK = 1 << 20;

    private static final int ANY_MODEL = ~0, SMALL_WIDTH = 160, SMALL_HEIGHT = 90;
    private static final float LINES_IT_WAS_DRAWN_FOR = 1440f, BRIGHTER = 0.45f, LIFTED = 0.055f, UNSEEN = 0f;
    private static final float[] FAR_SIDE = {1f};

    private static final FloatBuffer sides = BufferUtils.createFloatBuffer(9);
    private static GlProgram facings, glass, layOver;
    private static int wide, high;
    private static int farthest, farthestTarget, walls, wallsTarget, pane, paneTarget;

    static void draw(FrameContext frame) {
        float strength = Settings.GLASS.get();
        if (strength != UNSEEN && layOver == null) getReady(frame);
        if (strength == UNSEEN || !RVFTowedShape.isInPicture(MARK)) {
            Trace.noGlass();
            return;
        }
        long begun = System.nanoTime();
        Box body = TowedBody.box(MARK);
        int[] place = RVFTowedShape.place(frame);
        boolean minimized = place[2] == 0 || place[3] == 0;
        if (body != null && !minimized) drawOver(frame, MARK, body, place[2], place[3], strength);
        Trace.glass(body, System.nanoTime() - begun);
    }

    /** Forced by the graphics card: what it draws for the first time holds the picture, this glass for 147 ms on an RTX
     *  5090. The world's first picture may wait that long, one in the middle of a drive may not. */
    private static void getReady(FrameContext frame) {
        long begun = System.nanoTime();
        makePrograms();
        Box.Builder anyBox = new Box.Builder();
        anyBox.clear(0);
        anyBox.add(new Matrix4f(), new Vector3f(-1f), new Vector3f(1f));
        drawOver(frame, ANY_MODEL, anyBox.build(), SMALL_WIDTH, SMALL_HEIGHT, UNSEEN);
        Trace.glassReady(System.nanoTime() - begun);
    }

    private static void drawOver(FrameContext frame, int mark, Box body, int width, int height, float strength) {
        try {
            fit(width, height);
            drawFarthestWalls(frame, mark);
            findTheirFacings(frame);
            drawGlass(frame, body);
            layOver(frame, strength);
        } finally {
            giveBack(frame);
        }
    }

    /** Forced by Viewpoint: its model pass keeps the smallest depth, which is the farthest wall once near and far trade
     *  places. */
    private static void drawFarthestWalls(FrameContext frame, int mark) {
        GL30.glBindFramebuffer(GL30.GL_FRAMEBUFFER, farthestTarget);
        GL11.glViewport(0, 0, wide, high);
        Gl.resetState();
        GL30.glClearBufferfv(GL11.GL_DEPTH, 0, FAR_SIDE);
        GL11.glDepthRange(1.0, 0.0);
        RVFTowedShape.draw(frame, mark);
        Gl.resetState();
        GL11.glDisable(GL11.GL_DEPTH_TEST);
        GL11.glDepthMask(false);
        GL33.glBindSampler(Gl.UNIT_ADDON_0, 0);
        GL33.glBindSampler(Gl.UNIT_ADDON_1, 0);
    }

    private static void findTheirFacings(FrameContext frame) {
        GL30.glBindFramebuffer(GL30.GL_FRAMEBUFFER, wallsTarget);
        Gl.bind(Gl.UNIT_ADDON_0, farthest);
        facings.use();
        view(facings, frame);
        Gl.screenTriangle();
    }

    private static void drawGlass(FrameContext frame, Box body) {
        GL30.glBindFramebuffer(GL30.GL_FRAMEBUFFER, paneTarget);
        Gl.bind(Gl.UNIT_ADDON_0, walls);
        Gl.bind(Gl.UNIT_ADDON_1, RVFTowedShape.sceneDepth());
        glass.use();
        view(glass, frame);
        glass.set("uSquare", 0.5f * high * frame.scene.projection.m11());
        glass.set("uLine", high / LINES_IT_WAS_DRAWN_FOR);
        place(body, frame);
        Gl.screenTriangle();
    }

    private static void layOver(FrameContext frame, float strength) {
        int[] place = RVFTowedShape.place(frame);
        RVFTowedShape.bindPicture(frame);
        Gl.bind(Gl.UNIT_ADDON_0, pane);
        layOver.use();
        layOver.set("uPlace", place[0], place[1], place[2], place[3]);
        RVFTowedShape.bend(frame, layOver);
        GL11.glEnable(GL11.GL_BLEND);
        layOver.set("uStrength", BRIGHTER * strength);
        GL14.glBlendFuncSeparate(GL11.GL_DST_COLOR, GL11.GL_ONE, GL11.GL_ZERO, GL11.GL_ONE);
        Gl.screenTriangle();
        layOver.set("uStrength", LIFTED * strength);
        GL14.glBlendFuncSeparate(GL11.GL_ONE, GL11.GL_ONE, GL11.GL_ZERO, GL11.GL_ONE);
        Gl.screenTriangle();
    }

    private static void giveBack(FrameContext frame) {
        Gl.bind(Gl.UNIT_ADDON_0, 0);
        Gl.bind(Gl.UNIT_ADDON_1, 0);
        Gl.resetState();
        GL11.glDisable(GL11.GL_DEPTH_TEST);
        GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA);
        RVFTowedShape.bindPicture(frame);
    }

    private static void view(GlProgram program, FrameContext frame) {
        program.set("uPictureToScene", RVFTowedShape.pictureToScene(frame));
        program.set("uEye", frame.eyeX, frame.eyeY, frame.eyeZ);
        program.set("uSize", wide, high);
    }

    private static void place(Box body, FrameContext frame) {
        Vector3f corner = body.corner(0), lengths = new Vector3f();
        Vector3f[] fromIt = {body.corner(1).sub(corner), body.corner(2).sub(corner), body.corner(4).sub(corner)};
        putUprightSecond(corner, fromIt);
        sides.clear();
        for (int i = 0; i < 3; i++) {
            lengths.setComponent(i, fromIt[i].length());
            fromIt[i].normalize().get(3 * i, sides);
        }
        glass.setVec3s("uSides", sides);
        glass.set("uLengths", lengths.x, lengths.y, lengths.z);
        glass.set("uCorner", corner.x - frame.eyeX, corner.y - frame.eyeY, corner.z - frame.eyeZ);
    }

    static void putUprightSecond(Vector3f corner, Vector3f[] sides) {
        int upright = 0;
        for (int i = 1; i < 3; i++)
            if (Math.abs(sides[i].y) * sides[upright].length() > Math.abs(sides[upright].y) * sides[i].length()) upright = i;
        Vector3f up = sides[upright];
        sides[upright] = sides[1];
        sides[1] = up;
        if (up.y >= 0f) return;
        corner.add(up);
        up.negate();
    }

    private static void makePrograms() {
        facings = program("facings", GlassShaders.FACINGS);
        facings.sampler("uFarthest", Gl.UNIT_ADDON_0);
        glass = program("glass", GlassShaders.GLASS);
        glass.sampler("uWalls", Gl.UNIT_ADDON_0);
        glass.sampler("uScene", Gl.UNIT_ADDON_1);
        layOver = program("glass over the picture", GlassShaders.LAY_OVER);
        layOver.sampler("uGlass", Gl.UNIT_ADDON_0);
    }

    private static void fit(int width, int height) {
        if (width == wide && height == high) return;
        GL30.glDeleteFramebuffers(new int[] {farthestTarget, wallsTarget, paneTarget});
        GL11.glDeleteTextures(new int[] {farthest, walls, pane});
        wide = width;
        high = height;
        farthest = picture(GL30.GL_DEPTH_COMPONENT32F, GL11.GL_NEAREST);
        farthestTarget = target(GL30.GL_DEPTH_ATTACHMENT, farthest);
        walls = picture(GL30.GL_RGBA16F, GL11.GL_NEAREST);
        wallsTarget = target(GL30.GL_COLOR_ATTACHMENT0, walls);
        pane = picture(GL30.GL_R8, GL11.GL_LINEAR);
        paneTarget = target(GL30.GL_COLOR_ATTACHMENT0, pane);
    }

    private static GlProgram program(String name, String fragment) {
        return GlProgram.fromSources("RVF towed " + name, new GlProgram.Sources(GlassShaders.WHOLE_PICTURE, null, null, null, fragment),
            Map.of(), Map.of(), List.of("whole picture", name));
    }

    private static int picture(int format, int filter) {
        int made = GL45.glCreateTextures(GL11.GL_TEXTURE_2D);
        GL45.glTextureStorage2D(made, 1, format, wide, high);
        GL45.glTextureParameteri(made, GL11.GL_TEXTURE_MIN_FILTER, filter);
        GL45.glTextureParameteri(made, GL11.GL_TEXTURE_MAG_FILTER, filter);
        GL45.glTextureParameteri(made, GL11.GL_TEXTURE_WRAP_S, GL30.GL_CLAMP_TO_EDGE);
        GL45.glTextureParameteri(made, GL11.GL_TEXTURE_WRAP_T, GL30.GL_CLAMP_TO_EDGE);
        return made;
    }

    private static int target(int attachment, int picture) {
        int made = GL45.glCreateFramebuffers();
        GL45.glNamedFramebufferTexture(made, attachment, picture, 0);
        if (attachment == GL30.GL_DEPTH_ATTACHMENT) {
            GL45.glNamedFramebufferDrawBuffer(made, GL11.GL_NONE);
            GL45.glNamedFramebufferReadBuffer(made, GL11.GL_NONE);
        }
        int state = GL45.glCheckNamedFramebufferStatus(made, GL30.GL_FRAMEBUFFER);
        if (state != GL30.GL_FRAMEBUFFER_COMPLETE)
            throw new IllegalStateException("a framebuffer for the glass is not complete: 0x" + Integer.toHexString(state));
        return made;
    }

    private Glass() {}
}
