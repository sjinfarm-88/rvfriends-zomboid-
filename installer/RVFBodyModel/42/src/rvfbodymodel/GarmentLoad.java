package rvfbodymodel;

import java.lang.reflect.Field;
import zombie.core.skinnedmodel.model.ModelMesh;
import zombie.core.skinnedmodel.model.SkinningData;
import zombie.core.skinnedmodel.model.VertexBufferObject.VertexArray;

public final class GarmentLoad {
    private static Field skinnedMeshField;
    private static Field verticesField;
    private static Field elementsField;
    private static boolean broken;

    private GarmentLoad() {
    }

    public static void apply(Object scene, ModelMesh mesh, SkinningData skinnedTo) {
        if (broken || scene == null || mesh == null || mesh.getPath() == null) return;
        String path = mesh.getPath().getPath();
        boolean ours = path.contains(Garments.TAG);
        boolean gameBody = !ours && path.toLowerCase().endsWith("skinned/malebody");
        if (!ours && !gameBody) return;
        try {
            Object skinned = skinnedMesh(scene);
            if (skinned == null) return;
            VertexArray vertices = (VertexArray) verticesField.get(skinned);
            if (gameBody) {
                Garments.noteGameBody(path, vertices);
                return;
            }
            int[] elements = (int[]) elementsField.get(skinned);
            long start = System.nanoTime();
            if (Garments.reshape(path, vertices, elements, skinnedTo)) {
                System.out.println("[RVFBodyModel] fitted " + path + " (" + vertices.numVertices + " verts, " + (System.nanoTime() - start) / 1000000 + " ms)");
            }
        } catch (ReflectiveOperationException | RuntimeException e) {
            broken = true;
            System.out.println("[RVFBodyModel] garment fitting off: " + e);
        }
    }

    private static Object skinnedMesh(Object scene) throws ReflectiveOperationException {
        if (skinnedMeshField == null) {
            skinnedMeshField = scene.getClass().getDeclaredField("skinnedMesh");
            skinnedMeshField.setAccessible(true);
            Class<?> type = skinnedMeshField.getType();
            verticesField = type.getDeclaredField("vertices");
            verticesField.setAccessible(true);
            elementsField = type.getDeclaredField("elements");
            elementsField.setAccessible(true);
        }
        return skinnedMeshField.get(scene);
    }
}
