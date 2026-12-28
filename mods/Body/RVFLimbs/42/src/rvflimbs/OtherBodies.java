package rvflimbs;

import java.io.FileInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.lang.reflect.Field;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.EnumSet;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.zip.GZIPInputStream;
import jassimp.AiPostProcessSteps;
import jassimp.AiScene;
import jassimp.Jassimp;
import org.lwjgl.util.vector.Matrix4f;
import zombie.ZomboidFileSystem;
import zombie.core.skinnedmodel.ModelManager;
import zombie.core.skinnedmodel.model.Model;
import zombie.core.skinnedmodel.model.ModelMesh;
import zombie.core.skinnedmodel.model.VertexBufferObject.VertexArray;
import zombie.core.skinnedmodel.model.VertexBufferObject.VertexType;
import zombie.core.skinnedmodel.model.jassimp.JAssImpImporter;
import zombie.core.skinnedmodel.model.jassimp.ProcessedAiScene;
import zombie.core.skinnedmodel.model.jassimp.ProcessedAiSceneParams;
import zombie.fileSystem.FileTask;

public final class OtherBodies {
    private static final String MANS_LIMB = "bob_rvflimb", WOMANS_LIMB = "kate_rvflimb", MADE_FOR_OUR_BODY = "~";
    private static final EnumSet<AiPostProcessSteps> AS_THE_GAME_READS = EnumSet.of(
            AiPostProcessSteps.FIND_INSTANCES, AiPostProcessSteps.MAKE_LEFT_HANDED, AiPostProcessSteps.LIMIT_BONE_WEIGHTS, AiPostProcessSteps.TRIANGULATE,
            AiPostProcessSteps.OPTIMIZE_MESHES, AiPostProcessSteps.REMOVE_REDUNDANT_MATERIALS, AiPostProcessSteps.JOIN_IDENTICAL_VERTICES);
    private static final int SKIRT_SHEETS = 6;
    private static final Map<String, SkinnedShape> skinInFile = new HashMap<>();
    private static byte[] partOfDot;

    private OtherBodies() {
    }

    static String fileOf(boolean woman) {
        Model body = woman ? ModelManager.instance.femaleModel : ModelManager.instance.maleModel;
        return body == null || body.mesh == null ? null : body.mesh.fullPath;
    }

    public static synchronized SkinnedShape skin(boolean woman) {
        String file = fileOf(woman);
        if (file == null) return null;
        if (!skinInFile.containsKey(file)) skinInFile.put(file, read(file, woman));
        return skinInFile.get(file);
    }

    static synchronized byte[] partOfDot() throws IOException {
        if (partOfDot == null) {
            try (InputStream in = new GZIPInputStream(new FileInputStream(ZomboidFileSystem.instance.getString("media/RVFLimbs/skinparts.gz")))) {
                partOfDot = in.readAllBytes();
            }
        }
        return partOfDot;
    }

    private static SkinnedShape read(String file, boolean woman) {
        try {
            AiScene scene = Jassimp.importFile(file, AS_THE_GAME_READS);
            ProcessedAiSceneParams wanted = ProcessedAiSceneParams.create();
            wanted.scene = scene;
            ModelMesh skeleton = (woman ? ModelManager.instance.femaleModel : ModelManager.instance.maleModel).mesh.animationsMesh;
            wanted.skinnedTo = skeleton == null ? null : skeleton.skinningData;
            Loaded mesh = new Loaded(ProcessedAiScene.process(wanted));
            JAssImpImporter.takeOutTheTrash(scene);
            SkinnedShape skin = mesh.shape(true).without(partOfDot(), SKIRT_SHEETS);
            System.out.println("[RVFLimbs] limbs fit the " + (woman ? "woman" : "man") + " in " + file + " (" + mesh.vertices.numVertices + " corners)");
            return skin;
        } catch (ReflectiveOperationException | IOException | RuntimeException | LinkageError e) {
            System.out.println("[RVFLimbs] cannot fit limbs to the body in " + file + ": " + e);
            return null;
        }
    }

    public static void loaded(Object task, Object scene) {
        if (task == null || scene == null || ModelManager.noOpenGL) return;
        String name = null;
        try {
            name = nameOf(task);
            if (name == null || name.contains(MADE_FOR_OUR_BODY) || !name.startsWith(MANS_LIMB) && !name.startsWith(WOMANS_LIMB)) return;
            fit(name, scene, ((FileTask) task).getErrorMessage());
        } catch (ReflectiveOperationException | IOException | RuntimeException | LinkageError e) {
            System.out.println("[RVFLimbs] " + name + " stays as it is: " + e);
        }
    }

    private static String nameOf(Object task) throws ReflectiveOperationException {
        ModelMesh mesh = (ModelMesh) open(task.getClass(), "mesh").get(task);
        if (mesh == null || mesh.getPath() == null || mesh.getPath().getPath() == null) return null;
        String path = mesh.getPath().getPath().replace('\\', '/').toLowerCase(Locale.ROOT);
        return path.substring(path.lastIndexOf('/') + 1).split("[.|]")[0];
    }

    private static void fit(String name, Object scene, String file) throws ReflectiveOperationException, IOException {
        Path feel = beside(file, "feel"), fits = beside(file, "fits");
        if (!Files.isRegularFile(feel)) return;
        SkinnedShape skin = skin(name.startsWith(WOMANS_LIMB));
        if (skin == null) throw new IllegalStateException("no body to fit it to");
        Loaded mesh = new Loaded(scene);
        long start = System.nanoTime();
        LimbFit.Fitted placed = LimbFit.read(Files.readAllBytes(fits), Files.readAllBytes(feel)).on(mesh.shape(false), skin, Character.toUpperCase(name.charAt(name.length() - 1)));
        if (placed == null) throw new IllegalStateException("its points are not those of its tables, or the skeletons differ");
        mesh.place(placed);
        System.out.println("[RVFLimbs] fitted " + name + " to the loaded body, " + (System.nanoTime() - start) / 1_000_000 + " ms");
    }

    private static Path beside(String file, String ending) {
        return Path.of(file.substring(0, file.lastIndexOf('.') + 1) + ending);
    }

    private static Field open(Class<?> type, String name) throws NoSuchFieldException {
        Field field = type.getDeclaredField(name);
        field.setAccessible(true);
        return field;
    }

    private static final class Loaded {
        final VertexArray vertices;
        private final int[] triangles;
        private final String[] names;
        private final double[][] toBone;

        Loaded(Object scene) throws ReflectiveOperationException {
            Object skeleton = open(scene.getClass(), "skeleton").get(scene), mesh = open(scene.getClass(), "skinnedMesh").get(scene);
            if (skeleton == null || mesh == null) throw new IllegalStateException("no skinned mesh in the file");
            vertices = (VertexArray) open(mesh.getClass(), "vertices").get(mesh);
            triangles = ((int[]) open(mesh.getClass(), "elements").get(mesh)).clone();
            List<?> offsets = (List<?>) open(skeleton.getClass(), "skinOffsetMatrices").get(skeleton);
            names = new String[offsets.size()];
            toBone = new double[names.length][];
            for (Map.Entry<?, ?> bone : ((Map<?, ?>) open(skeleton.getClass(), "boneIndices").get(skeleton)).entrySet()) {
                int i = (Integer) bone.getValue();
                if (i < 0 || i >= names.length || !(offsets.get(i) instanceof Matrix4f m) || notInTheFile(m)) continue;
                names[i] = (String) bone.getKey();
                toBone[i] = new double[] {m.m00, m.m01, m.m02, m.m03, m.m10, m.m11, m.m12, m.m13, m.m20, m.m21, m.m22, m.m23};
            }
        }

        private static boolean notInTheFile(Matrix4f m) {
            return m.m00 == 1 && m.m11 == 1 && m.m22 == 1 && m.m03 == 0 && m.m13 == 0 && m.m23 == 0;
        }

        SkinnedShape shape(boolean whole) {
            float[] shares = whole ? read(VertexType.BlendWeightArray, 4) : null, bones = whole ? read(VertexType.BlendIndexArray, 4) : null;
            int[] boneOf = whole ? new int[bones.length] : null;
            for (int i = 0; whole && i < boneOf.length; i++) boneOf[i] = (int) bones[i];
            return new SkinnedShape(read(VertexType.VertexArray, 3), whole ? read(VertexType.TextureCoordArray, 2) : null, triangles, shares, boneOf, names, toBone);
        }

        private float[] read(VertexType what, int size) {
            int element = vertices.format.indexOf(what);
            if (element < 0) throw new IllegalStateException("no " + what + " in the mesh");
            float[] numbers = new float[vertices.numVertices * size];
            for (int i = 0; i < numbers.length; i++) numbers[i] = vertices.getElementFloat(i / size, element, i % size);
            return numbers;
        }

        void place(LimbFit.Fitted limb) {
            int points = vertices.format.indexOf(VertexType.VertexArray), weights = vertices.format.indexOf(VertexType.BlendWeightArray), bones = vertices.format.indexOf(VertexType.BlendIndexArray);
            for (int v = 0; v < vertices.numVertices; v++) {
                vertices.setElement(v, points, limb.points()[v * 3], limb.points()[v * 3 + 1], limb.points()[v * 3 + 2]);
                int k = v * 4;
                if (limb.weights()[k] <= 0) continue;
                vertices.setElement(v, weights, limb.weights()[k], limb.weights()[k + 1], limb.weights()[k + 2], limb.weights()[k + 3]);
                vertices.setElement(v, bones, limb.bones()[k], limb.bones()[k + 1], limb.bones()[k + 2], limb.bones()[k + 3]);
            }
        }
    }
}
