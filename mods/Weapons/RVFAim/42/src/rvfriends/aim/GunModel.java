package rvfriends.aim;

import java.lang.invoke.MethodHandles;
import java.lang.invoke.VarHandle;
import java.nio.ByteBuffer;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

import org.joml.Matrix4f;
import org.joml.Vector3f;
import org.lwjgl.opengl.GL11;
import org.lwjgl.opengl.GL15;
import org.lwjgl.system.MemoryUtil;

import viewpoint.render.HeldArms;
import viewpoint.render.ModelDraws;
import zombie.core.skinnedmodel.model.ModelInstance;
import zombie.core.skinnedmodel.model.ModelMesh;
import zombie.core.skinnedmodel.model.VertexBufferObject;
import zombie.scripting.objects.ModelAttachment;
import zombie.scripting.objects.ModelScript;

/** Knows which of the drawn models is the gun, and where its sights are. Runs on the thread that draws; a new gun is
 *  measured on a thread of its own. */
final class GunModel {
    static final String MUZZLE = "muzzle", REAR = "rvf_sight_rear", FRONT = "rvf_sight_front";
    static final String DOT = "rvf_sight_dot", RIM = "rvf_sight_rim", LENS = "_Lens";
    static final int FLOATS_A_DRAW = 68;
    static final VarHandle VALUES, PALETTE, SHADOW_PALETTE, BONES;
    private static final VarHandle MESHES, INSTANCES, ELEMENTS, BUFFER;
    private static final int KEPT_GUNS = 48;

    static {
        try {
            MethodHandles.Lookup draws = MethodHandles.privateLookupIn(ModelDraws.class, MethodHandles.lookup());
            VALUES = draws.findVarHandle(ModelDraws.class, "values", float[].class);
            PALETTE = draws.findVarHandle(ModelDraws.class, "palette", int[].class);
            SHADOW_PALETTE = draws.findVarHandle(ModelDraws.class, "shadowPalette", int[].class);
            BONES = draws.findVarHandle(ModelDraws.class, "bones", int.class);
            MESHES = draws.findVarHandle(ModelDraws.class, "meshes", ModelMesh[].class);
            INSTANCES = draws.findVarHandle(ModelDraws.class, "instances", ModelInstance[].class);
            MethodHandles.Lookup buffers = MethodHandles.privateLookupIn(VertexBufferObject.class, MethodHandles.lookup());
            ELEMENTS = buffers.findVarHandle(VertexBufferObject.class, "elements", int[].class);
            BUFFER = buffers.findVarHandle(VertexBufferObject.class, "handle", VertexBufferObject.Vbo.class);
        } catch (ReflectiveOperationException problem) {
            throw new ExceptionInInitializerError(problem);
        }
    }

    /** A sight line and which way is up, in the space of the gun's own mesh. For a red dot sight also the radius of its tube,
     *  0 on iron sights, and how far its rear lies ahead of the gun's rearmost point. */
    static final class Line {
        final Vector3f rear, front, up;
        final float opening, aheadOfButt;

        Line(Vector3f rear, Vector3f front, Vector3f up) {
            this(rear, front, up, 0, 0);
        }

        Line(Vector3f rear, Vector3f front, Vector3f up, float opening, float aheadOfButt) {
            this.rear = rear;
            this.front = front;
            this.up = up;
            this.opening = opening;
            this.aheadOfButt = aheadOfButt;
        }

        boolean redDot() {
            return opening > 0;
        }
    }

    /** One gun with the parts on it. */
    static final class Gun {
        final String name;
        final ModelMesh[] meshes;
        volatile Line line;
        volatile boolean refused, keepsLine, unmeasured;

        Gun(String name, ModelMesh[] meshes) {
            this.name = name;
            this.meshes = meshes;
        }

        private boolean madeOf(ModelMesh[] others) {
            if (others.length != meshes.length || others[0] != meshes[0]) return false;
            for (ModelMesh mesh : meshes) if (count(meshes, mesh) != count(others, mesh)) return false;
            return true;
        }

        private String madeOfNames() {
            StringBuilder names = new StringBuilder("made of");
            for (ModelMesh mesh : meshes) names.append(' ').append(mesh.getPath());
            return names.toString();
        }

        private static int count(ModelMesh[] all, ModelMesh wanted) {
            int count = 0;
            for (ModelMesh mesh : all) if (mesh == wanted) count++;
            return count;
        }
    }

    private static final ExecutorService measuring = Executors.newSingleThreadExecutor(work -> {
        Thread thread = new Thread(work, "RVFAim sights");
        thread.setDaemon(true);
        return thread;
    });
    private static final List<Gun> guns = new ArrayList<>();
    private static ModelInstance[] seen = new ModelInstance[0];
    private static ModelInstance gunInstance;
    private static int root = -1;
    private static Gun gun, lastGun;
    private static volatile boolean refused;

    /** True while the gun in hand has no sights this can use. */
    static boolean refused() {
        return refused;
    }

    /** The next drawn frame says anew whether the gun can be used: it may be another gun by now. */
    static void lookAgain() {
        refused = false;
    }

    static int root() {
        return root;
    }

    /** The sight line of the gun in hand, once it is known. */
    static Line inHand(ModelDraws source) {
        HeldArms arms = source.arms;
        ModelInstance[] instances = (ModelInstance[]) INSTANCES.get(source);
        boolean same = arms.heldCount == seen.length;
        for (int i = 0; same && i < seen.length; i++) same = instances[arms.held[i]] == seen[i];
        if (!same) look(source, arms, instances);
        else root = drawOf(arms, instances, gunInstance);
        boolean wrongSight = gun != null && gun.line != null && Trigger.optic && !gun.line.redDot();
        refused = gun != null && (gun.refused || wrongSight || gun.unmeasured && Aim.raised() == 0);
        return gun != null && root >= 0 && !refused ? gun.line : null;
    }

    /** The coated rear lens is for looking at the sight, not through it. */
    static boolean lens(ModelDraws source, int draw) {
        ModelInstance instance = ((ModelInstance[]) INSTANCES.get(source))[draw];
        return instance != null && instance.modelScript != null && instance.modelScript.getName().endsWith(LENS);
    }

    private static int drawOf(HeldArms arms, ModelInstance[] instances, ModelInstance wanted) {
        for (int i = 0; wanted != null && i < arms.heldCount; i++) if (instances[arms.held[i]] == wanted) return arms.held[i];
        return -1;
    }

    private static void look(ModelDraws source, HeldArms arms, ModelInstance[] instances) {
        ModelInstance heldBefore = gunInstance;
        seen = new ModelInstance[arms.heldCount];
        for (int i = 0; i < seen.length; i++) seen[i] = instances[arms.held[i]];
        gunInstance = null;
        for (ModelInstance instance : seen) {
            if (instance == null || instance.parentBoneName == null || attachment(instance, MUZZLE) == null) continue;
            if (gunInstance == null || "Bip01_Prop1".equals(instance.parentBoneName)) gunInstance = instance;
        }
        root = drawOf(arms, instances, gunInstance);
        if (root < 0) {
            gun = null;
            return;
        }
        ModelMesh[] meshes = (ModelMesh[]) MESHES.get(source);
        List<Integer> parts = new ArrayList<>();
        parts.add(root);
        for (int i = 0; i < seen.length; i++) if (seen[i] != gunInstance && partOf(seen[i], gunInstance)) parts.add(arms.held[i]);
        ModelMesh[] made = new ModelMesh[parts.size()];
        for (int i = 0; i < made.length; i++) made[i] = meshes[parts.get(i)];
        for (Gun known : guns) {
            if (known.madeOf(made)) {
                gun = lastGun = known;
                return;
            }
        }
        if (guns.size() >= KEPT_GUNS) guns.clear();
        Line before = lastGun != null && lastGun.meshes[0] == made[0] ? lastGun.line : null;
        gun = lastGun = new Gun(gunInstance.modelScript.getFullType(), made);
        gun.line = before;
        gun.keepsLine = before != null && (gunInstance == heldBefore || Aim.raised() > 0);
        guns.add(gun);
        measure(gun, source, instances, parts);
    }

    /** What sits on the muzzle is no part: the flash of a shot is drawn as a model there for a moment. */
    static boolean partOf(ModelInstance model, ModelInstance gun) {
        for (ModelInstance at = model; at != null && !MUZZLE.equals(at.attachmentNameParent); at = at.parent) {
            if (at.parent == gun) return true;
        }
        return false;
    }

    private static ModelAttachment attachment(ModelInstance instance, String name) {
        ModelScript script = instance == null ? null : instance.modelScript;
        return script == null ? null : script.getAttachmentById(name);
    }

    private static void measure(Gun gun, ModelDraws source, ModelInstance[] instances, List<Integer> parts) {
        float[] values = (float[]) VALUES.get(source);
        Matrix4f intoGun = new Matrix4f().set(values, root * FLOATS_A_DRAW).invertAffine();
        Matrix4f gunModel = modelSpace(gun.meshes[0]), gunMesh = new Matrix4f(gunModel).invertAffine();
        Vector3f muzzle = new Vector3f(attachment(gunInstance, MUZZLE).getOffset());
        Vector3f rear = null, front = null;
        float opening = 0;
        float[][] corners = new float[parts.size()][];
        int total = 0;
        for (int i = 0; i < corners.length; i++) {
            int draw = parts.get(i);
            Matrix4f place = new Matrix4f(intoGun).mul(new Matrix4f().set(values, draw * FLOATS_A_DRAW));
            place.mulLocal(gunModel);
            corners[i] = triangles(gun.meshes[i], place);
            total += corners[i].length;
            ModelAttachment ownRear = attachment(instances[draw], REAR), ownFront = attachment(instances[draw], FRONT);
            if (ownRear == null || ownFront == null) continue;
            ModelAttachment rim = attachment(instances[draw], RIM);
            boolean redDot = rim != null && attachment(instances[draw], DOT) != null;
            if (rim != null && !redDot || rim == null && opening > 0) continue;
            Matrix4f fromModel = place.mul(modelSpace(gun.meshes[i]).invertAffine());
            rear = fromModel.transformPosition(new Vector3f(ownRear.getOffset()));
            front = fromModel.transformPosition(new Vector3f(ownFront.getOffset()));
            if (redDot) opening = fromModel.transformPosition(new Vector3f(rim.getOffset())).distance(rear);
        }
        if (rear != null) {
            double up = rear.z >= muzzle.z ? 1 : -1;
            finish(gun, GunShape.Sights.found(new double[] {rear.x, rear.y, rear.z}, new double[] {front.x, front.y, front.z},
                up, opening > 0 ? "red dot" : "its own marks"), gunMesh, opening, opening > 0 ? rear.y - rearmost(corners) : 0);
            return;
        }
        float[] all = new float[total];
        int at = 0;
        for (float[] part : corners) {
            System.arraycopy(part, 0, all, at, part.length);
            at += part.length;
        }
        ModelAttachment optic = attachment(gunInstance, "scope");
        double opticHeight = optic == null ? Double.NaN : optic.getOffset().z;
        measuring.execute(() -> {
            GunShape.Sights sights;
            try {
                sights = GunShape.measure(all, muzzle.x, muzzle.y, muzzle.z, opticHeight);
            } catch (Throwable problem) {
                sights = GunShape.Sights.none("measuring it failed: " + problem);
            }
            finish(gun, sights, gunMesh, 0, 0);
        });
    }

    private static float rearmost(float[][] corners) {
        float least = Float.POSITIVE_INFINITY;
        for (float[] part : corners) for (int i = 1; i < part.length; i += 3) least = Math.min(least, part[i]);
        return least;
    }

    private static void finish(Gun gun, GunShape.Sights sights, Matrix4f gunMesh, float opening, float aheadOfButt) {
        if (!sights.usable()) {
            if (gun.keepsLine) {
                gun.unmeasured = true;
                Aim.say(gun.name + " keeps its sights with other parts on it, " + gun.madeOfNames() + ": " + sights.problem);
                return;
            }
            gun.line = null;
            gun.refused = true;
            Aim.say(gun.name + " stays at the hip, " + gun.madeOfNames() + ": " + sights.problem);
            return;
        }
        float toMesh = gunMesh.getScale(new Vector3f()).y;
        gun.line = new Line(gunMesh.transformPosition(vector(sights.rear)), gunMesh.transformPosition(vector(sights.front)),
            gunMesh.transformDirection(new Vector3f(0, 0, (float) sights.up)), opening * toMesh, aheadOfButt * toMesh);
        Aim.say(String.format(Locale.ROOT, "%s, %d parts: %s, rear %.4f %.4f %.4f, front %.4f %.4f %.4f, up %+.0f",
            gun.name, gun.meshes.length, sights.kind, sights.rear[0], sights.rear[1], sights.rear[2], sights.front[0],
            sights.front[1], sights.front[2], sights.up));
    }

    private static Vector3f vector(double[] point) {
        return new Vector3f((float) point[0], (float) point[1], (float) point[2]);
    }

    /** From a mesh's own space to the one its script places attachments in. */
    private static Matrix4f modelSpace(ModelMesh mesh) {
        return mesh.transform == null ? new Matrix4f() : new Matrix4f(mesh.transform).transpose();
    }

    private static float[] triangles(ModelMesh mesh, Matrix4f place) {
        VertexBufferObject.Vbo buffer = (VertexBufferObject.Vbo) BUFFER.get(mesh.vb);
        int[] elements = (int[]) ELEMENTS.get(mesh.vb);
        int bound = GL11.glGetInteger(GL15.GL_ARRAY_BUFFER_BINDING);
        GL15.glBindBuffer(GL15.GL_ARRAY_BUFFER, buffer.vboId);
        ByteBuffer read = MemoryUtil.memAlloc(GL15.glGetBufferParameteri(GL15.GL_ARRAY_BUFFER, GL15.GL_BUFFER_SIZE));
        try {
            GL15.glGetBufferSubData(GL15.GL_ARRAY_BUFFER, 0, read);
            float[] corners = new float[elements.length / 3 * 9];
            Vector3f corner = new Vector3f();
            for (int i = 0; i < corners.length / 3; i++) {
                int at = elements[i] * buffer.vertexStride;
                place.transformPosition(corner.set(read.getFloat(at), read.getFloat(at + 4), read.getFloat(at + 8)));
                corners[i * 3] = corner.x;
                corners[i * 3 + 1] = corner.y;
                corners[i * 3 + 2] = corner.z;
            }
            return corners;
        } finally {
            MemoryUtil.memFree(read);
            GL15.glBindBuffer(GL15.GL_ARRAY_BUFFER, bound);
        }
    }

    private GunModel() {}
}
