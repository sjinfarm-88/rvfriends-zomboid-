package rvfriends.normals;

import java.lang.invoke.MethodHandle;
import java.lang.invoke.MethodHandles;
import java.lang.invoke.MethodType;
import java.util.Arrays;
import java.util.Locale;
import org.lwjgl.opengl.GL11;
import org.lwjgl.opengl.GL12;
import org.lwjgl.opengl.GL13;
import zombie.core.textures.Texture;

/** Gives the pictures of models smaller copies of themselves, so that fine detail doesn't glitter from a distance. The game makes none. */
final class SmallerCopies {
    /** Enough against the glitter. In still smaller ones, the parts of a picture would run into each other. */
    private static final int COPIES = 5;
    private static final long NANOS_A_FRAME = 1_000_000;
    private static final int NEW = 0, DONE = -1, REFUSED = -2;

    private final Shrinker shrinker = new Shrinker();
    /** For each picture's number on the graphics card: one of the above, or the frame from which on it counts as settled. */
    private int[] states = new int[4096];
    private int frame, made, refused, nextReport = 1;
    private long bytes, waited, spent, slowest;
    private MethodHandle viewpointForget;

    void frame(Texture[] textures, int count) throws Throwable {
        frame++;
        if (!Settings.SMOOTH.get()) {
            dropAll();
            return;
        }
        long end = System.nanoTime() + NANOS_A_FRAME;
        for (int draw = 0; draw < count; draw++) {
            Texture texture = textures[draw];
            if (texture == null || !texture.isReady()) {
                continue;
            }
            int id = texture.getID();
            if (id > 0 && waits(id)) {
                make(id);
                if (System.nanoTime() > end) {
                    return;
                }
            }
        }
    }

    /** The game paints dirt, blood and dye into a picture that it uses again and again. Things on the ground are even painted anew every frame. */
    void repainted(int id) {
        if (state(id) == DONE) {
            limit(id, 0);
        }
        set(id, frame + 2);
    }

    /** The number may soon belong to another picture, which has no copies. */
    void deleted(int id) throws Throwable {
        if (state(id) == DONE) {
            forgetInViewpoint(id);
        }
        set(id, NEW);
    }

    private boolean waits(int id) {
        int state = state(id);
        return state >= NEW && state <= frame;
    }

    private void make(int id) throws Throwable {
        long asked = System.nanoTime();
        int bound = GL11.glGetInteger(GL11.GL_TEXTURE_BINDING_2D);
        // The first question waits until the driver has caught up with the game, or with the screen. That is not our work.
        long began = System.nanoTime();
        waited += began - asked;
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, id);
        boolean has = state(id) == NEW && levelWidth(1) > 0 && GL11.glGetTexParameteri(GL11.GL_TEXTURE_2D, GL12.GL_TEXTURE_MAX_LEVEL) > 0;
        if (!has) {
            GL11.glGetError();
            int copies = copiesFor(Math.min(levelWidth(0), levelHeight(0)));
            GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL12.GL_TEXTURE_MAX_LEVEL, copies);
            boolean worked = copies > 0 && shrinker.shrink(copies);
            GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL12.GL_TEXTURE_MAX_LEVEL, worked ? copies : 0);
            count(worked, levelWidth(0) * (long) levelHeight(0), System.nanoTime() - began);
            set(id, worked ? DONE : REFUSED);
        } else {
            set(id, DONE);
        }
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, bound);
        forgetInViewpoint(id);
    }

    private static int copiesFor(int size) {
        return Math.min(COPIES, Math.max(29 - Integer.numberOfLeadingZeros(Math.max(size, 1)), 0));
    }

    private void count(boolean worked, long texels, long nanos) {
        made += worked ? 1 : 0;
        refused += worked ? 0 : 1;
        bytes += worked && compressed() ? texels / 3 : worked ? texels * 4 / 3 : 0;
        spent += nanos;
        slowest = Math.max(slowest, nanos);
        if (!worked && refused == 1) {
            Log.say(String.format("smaller copies: the first picture without any is %d x %d of kind %x", levelWidth(0), levelHeight(0), shrinker.lastFormat));
        }
        if (made + refused == nextReport) {
            nextReport *= 4;
            Log.say(String.format(Locale.ENGLISH, "smaller copies: %d pictures, %d refused, about %.1f MB, %.2f ms each, slowest %.2f ms, waiting before it %.2f ms",
                    made, refused, bytes / 1e6, spent / 1e6 / (made + refused), slowest / 1e6, waited / 1e6 / (made + refused)));
        }
    }

    private void dropAll() {
        if (made == 0) {
            return;
        }
        for (int id = 1; id < states.length; id++) {
            if (states[id] == DONE) {
                limit(id, 0);
                states[id] = frame;
            }
        }
        made = 0;
    }

    private static void limit(int id, int level) {
        int bound = GL11.glGetInteger(GL11.GL_TEXTURE_BINDING_2D);
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, id);
        GL11.glTexParameteri(GL11.GL_TEXTURE_2D, GL12.GL_TEXTURE_MAX_LEVEL, level);
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, bound);
    }

    private static int levelWidth(int level) {
        return GL11.glGetTexLevelParameteri(GL11.GL_TEXTURE_2D, level, GL11.GL_TEXTURE_WIDTH);
    }

    private static int levelHeight(int level) {
        return GL11.glGetTexLevelParameteri(GL11.GL_TEXTURE_2D, level, GL11.GL_TEXTURE_HEIGHT);
    }

    private static boolean compressed() {
        return GL11.glGetTexLevelParameteri(GL11.GL_TEXTURE_2D, 0, GL13.GL_TEXTURE_COMPRESSED) != 0;
    }

    /** Viewpoint remembers for every picture whether it has smaller copies. */
    private void forgetInViewpoint(int id) throws Throwable {
        if (viewpointForget == null) {
            Class<?> filter = Class.forName("viewpoint.render.TextureFilter", false, Texture.class.getClassLoader());
            viewpointForget = MethodHandles.privateLookupIn(filter, MethodHandles.lookup())
                    .findStatic(filter, "forget", MethodType.methodType(void.class, int.class));
        }
        viewpointForget.invoke(id);
    }

    private int state(int id) {
        return id < states.length ? states[id] : NEW;
    }

    private void set(int id, int state) {
        if (id >= states.length) {
            states = Arrays.copyOf(states, Math.max(id + 1, states.length * 2));
        }
        states[id] = state;
    }
}
