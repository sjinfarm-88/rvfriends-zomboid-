package rvfriends.drivingview;

import java.util.concurrent.CompletableFuture;

import org.joml.Matrix4f;
import org.joml.Vector3f;

import viewpoint.render.RVFTowedShape;
import zombie.core.skinnedmodel.model.ModelMesh;

final class TowedBody {
    private static final Box.Builder builder = new Box.Builder();
    private static final Matrix4f placed = new Matrix4f();
    private static ModelMesh body, measured;
    private static float largest;
    private static CompletableFuture<BodyWalls> walls;

    static Box box(int mark) {
        largest = 0f;
        RVFTowedShape.models(mark, TowedBody::keepTheLargest);
        if (largest == 0f) return null;
        if (body != measured) measure();
        if (body != measured || !walls.isDone()) return null;
        BodyWalls found = walls.join();
        builder.clear(0);
        builder.add(placed, found.low, found.high);
        return builder.build();
    }

    private static void keepTheLargest(ModelMesh mesh, Matrix4f itsPlace) {
        Vector3f low = mesh.minXyz, high = mesh.maxXyz;
        float size = Math.abs(itsPlace.determinant3x3()) * (high.x - low.x) * (high.y - low.y) * (high.z - low.z);
        if (!(size > largest)) return;
        largest = size;
        body = mesh;
        placed.set(itsPlace);
    }

    private static void measure() {
        float[] triangles = RVFTowedShape.triangles(body);
        boolean stillLoading = triangles.length == 0;
        if (stillLoading) return;
        measured = body;
        Vector3f low = new Vector3f(body.minXyz), high = new Vector3f(body.maxXyz);
        walls = CompletableFuture.supplyAsync(() -> new BodyWalls(triangles, low, high));
    }

    private TowedBody() {}
}
