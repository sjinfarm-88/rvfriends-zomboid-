import java.io.File;
import java.io.OutputStream;
import java.lang.management.ManagementFactory;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.zip.GZIPOutputStream;
import org.lwjgl.util.vector.Matrix4f;
import rvflimbs.OtherBodies;
import rvflimbs.SkinCuts;
import rvflimbs.SkinEnd;
import rvflimbs.SkinnedShape;
import zombie.ZomboidFileSystem;
import zombie.asset.AssetPath;
import zombie.core.skinnedmodel.ModelManager;
import zombie.core.skinnedmodel.model.FileTask_LoadMesh;
import zombie.core.skinnedmodel.model.Model;
import zombie.core.skinnedmodel.model.ModelMesh;
import zombie.core.skinnedmodel.model.VertexBufferObject.VertexArray;
import zombie.core.skinnedmodel.model.VertexBufferObject.VertexFormat;
import zombie.core.skinnedmodel.model.VertexBufferObject.VertexType;
import zombie.core.skinnedmodel.visual.ItemVisuals;

/** An arm that is a plain tube along x, and a cuff and a plate made for a thicker one. All lengths in millimetres. */
public class FitTest {
    private static final float MM = 1840;
    private static final String[] BONES = {"Bip01_L_UpperArm", "Bip01_L_Forearm", "Bip01_L_Hand"};
    private static final double[] JOINTS = {0, 270, 520};
    private static final int LENGTH = 600, AROUND = 48, RINGS = 60, THIN = 40, THICK = 50, OVER = 2, PLATE = 25;
    private static final int CUFF_RINGS = 6, CUFF_AROUND = 24, CUFF = CUFF_RINGS * CUFF_AROUND, FIRST = 100, STEP = 12;
    private static int passed, failed;

    private static final sun.misc.Unsafe UNSAFE;
    static {
        try {
            Field unsafe = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
            unsafe.setAccessible(true);
            UNSAFE = (sun.misc.Unsafe) unsafe.get(null);
        } catch (ReflectiveOperationException e) {
            throw new IllegalStateException(e);
        }
    }

    private static void check(boolean ok, String what) {
        if (ok) passed++; else failed++;
        System.out.println((ok ? "ok    " : "FAIL  ") + what);
    }

    private static Field field(Class<?> type, String name) throws NoSuchFieldException {
        for (Class<?> c = type; c != null; c = c.getSuperclass()) {
            for (Field f : c.getDeclaredFields()) {
                if (!f.getName().equals(name)) continue;
                f.setAccessible(true);
                return f;
            }
        }
        throw new NoSuchFieldException(name);
    }

    private static void set(Object of, String name, Object value) throws ReflectiveOperationException {
        UNSAFE.putObject(of, UNSAFE.objectFieldOffset(field(of.getClass(), name)), value);
    }

    private static <T> T bare(Class<T> type) throws InstantiationException {
        return type.cast(UNSAFE.allocateInstance(type));
    }

    private static double[][] toBones() {
        double[][] rows = new double[BONES.length][];
        for (int i = 0; i < rows.length; i++) rows[i] = new double[] {1, 0, 0, -JOINTS[i] / MM, 0, 1, 0, -.001, 0, 0, 1, 0};
        return rows;
    }

    private static float[] tube(int around, int rings, double first, double step, double radius) {
        float[] points = new float[around * rings * 3];
        for (int i = 0; i < around * rings; i++) {
            double turn = 2 * Math.PI * (i % around) / around;
            points[i * 3] = (float) ((first + i / around * step) / MM);
            points[i * 3 + 1] = (float) (radius * Math.cos(turn) / MM);
            points[i * 3 + 2] = (float) (radius * Math.sin(turn) / MM);
        }
        return points;
    }

    private static SkinnedShape arm(double radius) {
        int across = AROUND + 1, n = across * (RINGS + 1);
        float[] points = new float[n * 3], uv = new float[n * 2], weights = new float[n * 4];
        int[] bones = new int[n * 4], triangles = new int[AROUND * RINGS * 6];
        for (int v = 0, t = 0; v < n; v++) {
            int col = v % across, row = v / across;
            double along = (double) LENGTH * row / RINGS, turn = 2 * Math.PI * col / AROUND;
            points[v * 3] = (float) (along / MM);
            points[v * 3 + 1] = (float) (radius * Math.cos(turn) / MM);
            points[v * 3 + 2] = (float) (radius * Math.sin(turn) / MM);
            uv[v * 2] = .1f + .8f * col / AROUND / 2;
            uv[v * 2 + 1] = .1f + .8f * row / RINGS;
            weights[v * 4] = 1;
            bones[v * 4] = along < JOINTS[1] ? 0 : along < JOINTS[2] ? 1 : 2;
            if (col == AROUND || row == RINGS) continue;
            for (int corner : new int[] {v, v + 1, v + across, v + 1, v + across + 1, v + across}) triangles[t++] = corner;
        }
        return new SkinnedShape(points, uv, triangles, weights, bones, BONES, toBones());
    }

    private static float[] limb() {
        float[] points = tube(CUFF_AROUND, CUFF_RINGS + 1, FIRST, STEP, THICK + OVER);
        for (int i = CUFF; i < points.length / 3; i++) {
            points[i * 3] = (float) ((FIRST + 20 + i % 4 * 10) / MM);
            points[i * 3 + 1] = (float) ((THICK + OVER + 3) / MM);
            points[i * 3 + 2] = (float) ((i / 4 % 6 * 5 - PLATE / 2.) / MM);
        }
        return points;
    }

    private static void name(ByteBuffer into, String name) {
        into.put(Arrays.copyOf(name.getBytes(StandardCharsets.US_ASCII), 16));
    }

    private static void tables(Path mesh, float[] points) throws Exception {
        int n = points.length / 3, m = CUFF_AROUND * CUFF_RINGS;
        ByteBuffer fits = ByteBuffer.allocate(16 + n * 12 + 16 + n * 6).order(ByteOrder.LITTLE_ENDIAN);
        fits.putInt(0x46465652).putInt(1).putInt(n).putInt(1);
        for (float p : points) fits.putFloat(p);
        name(fits, "thick");
        Files.write(mesh.resolveSibling(mesh.getFileName() + ".fits"), fits.array());

        ByteBuffer feel = ByteBuffer.allocate(32 + n * 2 + m * 37 + 1 + 32 + n * 4).order(ByteOrder.LITTLE_ENDIAN);
        feel.putInt(0x41465652).putInt(2).putInt(n).putInt(m);
        name(feel, "thick");
        for (int i = 0; i < n; i++) feel.put((byte) 255);
        for (int i = 0; i < n; i++) feel.put((byte) (i < CUFF ? 255 : 0));
        float[] place = tube(CUFF_AROUND, CUFF_RINGS, FIRST, STEP, THICK), out = tube(CUFF_AROUND, CUFF_RINGS, 0, 0, MM);
        for (float p : place) feel.putFloat(p);
        for (float p : out) feel.putFloat(p);
        for (int i = 0; i < m; i++) feel.putFloat(1).putFloat(0).putFloat(0);
        for (int i = 0; i < m; i++) feel.put((byte) 1);
        feel.put((byte) 2);
        name(feel, BONES[0]);
        name(feel, BONES[1]);
        for (int i = 0; i < n; i++) feel.put((byte) (i < CUFF ? 255 : 0));
        feel.put(new byte[n]);
        for (int i = 0; i < n; i++) feel.put((byte) 1);
        feel.put(new byte[n]);
        Files.write(mesh.resolveSibling(mesh.getFileName() + ".feel"), feel.array());
    }

    private static <T> T scene(Class<T> type, float[] points, SkinnedShape skin) throws Exception {
        String at = "zombie.core.skinnedmodel.model.jassimp.";
        Object skeleton = bare(Class.forName(at + "ImportedSkeleton")), mesh = bare(Class.forName(at + "ImportedSkinnedMesh"));
        Map<String, Integer> index = new HashMap<>();
        List<Matrix4f> offsets = new ArrayList<>();
        for (double[] row : toBones()) {
            Matrix4f m = new Matrix4f();
            m.m03 = (float) row[3];
            m.m13 = (float) row[7];
            index.put(BONES[offsets.size()], offsets.size());
            offsets.add(m);
        }
        set(skeleton, "boneIndices", index);
        set(skeleton, "skinOffsetMatrices", offsets);
        VertexFormat format = new VertexFormat(5);
        format.setElement(0, VertexType.VertexArray, 12);
        format.setElement(1, VertexType.NormalArray, 12);
        format.setElement(2, VertexType.BlendWeightArray, 16);
        format.setElement(3, VertexType.BlendIndexArray, 16);
        format.setElement(4, VertexType.TextureCoordArray, 8);
        format.calculate();
        VertexArray vertices = new VertexArray(format, points.length / 3);
        for (int v = 0; v < vertices.numVertices; v++) {
            vertices.setElement(v, 0, points[v * 3], points[v * 3 + 1], points[v * 3 + 2]);
            vertices.setElement(v, 2, 1, 0, 0, 0);
            vertices.setElement(v, 3, skin == null ? 2 : skin.bones[v * 4], 0, 0, 0);
            if (skin != null) vertices.setElement(v, 4, skin.uv[v * 2], skin.uv[v * 2 + 1]);
        }
        set(mesh, "vertices", vertices);
        set(mesh, "elements", skin == null ? new int[0] : skin.triangles);
        T scene = bare(type);
        set(scene, "skeleton", skeleton);
        set(scene, "skinnedMesh", mesh);
        return scene;
    }

    private static VertexArray vertices(Object scene) throws ReflectiveOperationException {
        Object mesh = field(scene.getClass(), "skinnedMesh").get(scene);
        return (VertexArray) field(mesh.getClass(), "vertices").get(mesh);
    }

    private static VertexArray load(String mesh, Path file) throws Exception {
        Object task = bare(FileTask_LoadMesh.class);
        ModelMesh into = bare(ModelMesh.class);
        set(into, "path", new AssetPath("media/models_X/Skinned/RVFLimbs/" + mesh + ".fbx"));
        set(task, "mesh", into);
        set(task, "fileName", file + ".fbx");
        Object scene = scene(Class.forName("zombie.core.skinnedmodel.model.jassimp.ProcessedAiScene"), limb(), null);
        OtherBodies.loaded(task, scene);
        return vertices(scene);
    }

    private static double at(VertexArray v, int point, int axis) {
        return v.getElementFloat(point, 0, axis) * MM;
    }

    private static boolean untouched(VertexArray v) {
        float[] want = limb();
        for (int i = 0; i < want.length; i++) if (v.getElementFloat(i / 3, 0, i % 3) != want[i]) return false;
        return true;
    }

    private static void body(String field, String file) throws Exception {
        Model model = bare(Model.class);
        ModelMesh mesh = bare(ModelMesh.class);
        mesh.fullPath = file;
        set(model, "mesh", mesh);
        set(ModelManager.instance, field, model);
    }

    private static void ownFile(String own, Path file) throws Exception {
        ZomboidFileSystem files = ZomboidFileSystem.instance;
        files.base.absoluteFile = files.base.canonicalFile = new File(".").getCanonicalFile();
        files.base.canonicalUri = files.base.canonicalFile.toURI();
        files.base.lowercaseUri = new File(files.base.canonicalFile.getPath().toLowerCase(Locale.ROOT)).toURI();
        files.activeFileMap.put(own.toLowerCase(Locale.ROOT), file.toFile().getCanonicalPath());
    }

    @SuppressWarnings("unchecked")
    private static void cuffCloses(Path dir) throws Exception {
        ((Map<String, SkinnedShape>) field(OtherBodies.class, "skinInFile").get(null)).put("/a/slim/man.x", arm(THIN));
        body("maleModel", "/a/slim/man.x");
        Path file = dir.resolve("Bob_RVFLimbTestArm_L");
        tables(file, limb());
        VertexArray cuff = load("Bob_RVFLimbTestArm_L", file);
        double least = 999, most = 0, slid = 0, held = 1, bent = 0;
        for (int i = 0; i < CUFF; i++) {
            double r = Math.hypot(at(cuff, i, 1), at(cuff, i, 2));
            least = Math.min(least, r);
            most = Math.max(most, r);
            slid = Math.max(slid, Math.abs(at(cuff, i, 0) - (FIRST + i / CUFF_AROUND * STEP)));
            held = Math.min(held, cuff.getElementFloat(i, 3, 0) == 0 ? cuff.getElementFloat(i, 2, 0) : 0);
        }
        float[] made = limb();
        for (int i = CUFF; i < made.length / 3; i++) {
            for (int k = 0; k < 3; k++) bent = Math.max(bent, Math.abs(at(cuff, i, k) - at(cuff, CUFF, k) - (made[i * 3 + k] - made[CUFF * 3 + k]) * MM));
        }
        check(least > THIN && most < THIN + OVER + 1.5, String.format("a cuff made for a %d mm arm lies on one of %d mm: %.1f to %.1f from its middle", THICK, THIN, least, most));
        check(slid < 1, String.format("it doesn't slide along the arm: %.2f mm", slid));
        check(held > .99, "it bends with the bone the skin under it follows");
        check(bent < .01 && at(cuff, CUFF, 1) < THICK, String.format("a hard plate moves in and keeps its shape: %.3f mm", bent));
        check(untouched(load("Bob_RVFLimbTestArm_L~m_slim", file)), "the copy for one of our own bodies stays as it was made");
        check(untouched(load("Bob_RVFLimbOther_L", dir.resolve("Bob_RVFLimbOther_L"))), "a limb without a feel table stays as it is in the file");
    }

    private static void skinEnds() {
        byte[] all = new byte[SkinEnd.SIZE * SkinEnd.SIZE];
        Arrays.fill(all, (byte) 1);
        int below = 150, wrong = 0, dots = 0;
        byte[] stays = SkinEnd.stays(arm(THIN), 'L', SkinEnd.Bone.UPPER_ARM, below, all, 1);
        for (int row = (int) (.12 * SkinEnd.SIZE); row < .88 * SkinEnd.SIZE; row++) {
            double along = ((row + .5) / SkinEnd.SIZE - .1) / .8 * LENGTH;
            if (Math.abs(along - below) < 1) continue;
            for (int col = (int) (.12 * SkinEnd.SIZE); col < .48 * SkinEnd.SIZE; col++, dots++) {
                if (stays[row * SkinEnd.SIZE + col] == 1 != along < below) wrong++;
            }
        }
        check(wrong == 0, "the skin ends " + below + " mm below the shoulder: " + wrong + " of " + dots + " dots wrong");
        Arrays.fill(all, (byte) 2);
        byte[] other = SkinEnd.stays(arm(THIN), 'L', SkinEnd.Bone.UPPER_ARM, below, all, 1);
        check(new String(other, StandardCharsets.ISO_8859_1).chars().allMatch(dot -> dot == 0), "the picture of one body part holds no dot of another");
    }

    private static void dressedWhileLoading(Path dir) throws Exception {
        Class<?> scenes = Class.forName("zombie.core.skinnedmodel.model.jassimp.ProcessedAiScene");
        SkinnedShape arm = arm(THIN);
        scenes.getField("next").set(null, scene(scenes, arm.points, arm));
        try (OutputStream out = new GZIPOutputStream(Files.newOutputStream(dir.resolve("skinparts.gz")))) {
            out.write(new byte[SkinEnd.SIZE * SkinEnd.SIZE]);
        }
        ownFile("media/RVFLimbs/skinparts.gz", dir.resolve("skinparts.gz"));
        body("maleModel", "/a/man/read/slowly.x");
        Method own = SkinCuts.class.getDeclaredMethod("own", String.class, boolean.class, ItemVisuals.class);
        own.setAccessible(true);
        boolean[] done = new boolean[2];
        Thread loader = new Thread(() -> done[0] = OtherBodies.skin(false) != null, "loads a limb"), dresser = new Thread(() -> {
            try {
                String drawn = "media/textures/Clothes/RVFLimbs/Masks/Half_LA";
                done[1] = drawn.equals(own.invoke(null, drawn, false, new ItemVisuals()));
            } catch (ReflectiveOperationException e) {
                e.printStackTrace();
            }
        }, "dresses a character");
        loader.setDaemon(true);
        dresser.setDaemon(true);
        loader.start();
        Thread.sleep(100);
        dresser.start();
        loader.join(5000);
        dresser.join(5000);
        check(ManagementFactory.getThreadMXBean().findDeadlockedThreads() == null && done[0] && done[1], "a character is dressed while the body is being read, and neither waits for ever");
    }

    public static void main(String[] args) throws Exception {
        Path dir = Files.createTempDirectory("fit");
        if (args.length > 0) {
            dressedWhileLoading(dir);
        } else {
            cuffCloses(dir);
            skinEnds();
        }
        System.out.println("=== fit: " + passed + " passed, " + failed + " failed ===");
        System.exit(failed == 0 ? 0 : 1);
    }
}
