package rvfriends.roadphysics;

import java.util.ArrayList;
import java.util.List;
import org.joml.Matrix4f;
import org.joml.Vector3f;
import zombie.core.skinnedmodel.ModelManager;
import zombie.core.skinnedmodel.model.Model;
import zombie.core.skinnedmodel.model.ModelInstance;
import zombie.core.skinnedmodel.model.VehicleSubModelInstance;
import zombie.scripting.ScriptManager;
import zombie.vehicles.BaseVehicle;

/** Pieces of rope drawn as extra parts of a vehicle, so that the game lights and hides them together with it. */
final class Strand {
    static final String ROPE = "Base.RVF_WinchCable";
    static final String HOOK = "Base.RVF_WinchHook";

    private final BaseVehicle holder;
    private final List<VehicleSubModelInstance> pieces = new ArrayList<>();
    private final Vector3f along = new Vector3f();
    private ModelManager.ModelSlot slot;
    private ModelInstance body;
    private int used;

    Strand(BaseVehicle holder) {
        this.holder = holder;
    }

    void begin() {
        used = 0;
        ModelManager.ModelSlot now = holder.sprite == null ? null : holder.sprite.modelSlot;
        ModelInstance drawn = now == null ? null : now.model;
        if (now == slot && drawn == body) return;
        pieces.clear();
        slot = now;
        body = drawn;
    }

    /** from and to are places of the physics library, whose x runs the other way in the game's drawing */
    void lay(String model, Vector3f from, Vector3f to, boolean stretch) {
        if (body == null || !slot.active) return;
        VehicleSubModelInstance piece = piece(used, model);
        if (piece == null) return;
        used++;
        Vector3f origin = holder.jniTransform.origin;
        to.sub(from, along);
        along.x = -along.x;
        float length = along.length();
        Matrix4f place = piece.modelInfo.renderTransform.translation(origin.x - from.x, from.y - origin.y, from.z - origin.z);
        if (length > 1e-3f) place.rotateTowards(along.x, along.y, along.z, 0f, 1f, 0.001f);
        if (stretch) place.scale(1f, 1f, length);
    }

    void end() {
        while (pieces.size() > used) {
            VehicleSubModelInstance left = pieces.remove(pieces.size() - 1);
            slot.sub.remove(left);
            body.sub.remove(left);
        }
    }

    void remove() {
        begin();
        end();
    }

    private VehicleSubModelInstance piece(int index, String name) {
        Model model = ScriptManager.instance.getModelScript(name) == null ? null : ModelManager.instance.getLoadedModel(name);
        if (model == null) return null;
        if (index < pieces.size() && pieces.get(index).model == model) return pieces.get(index);
        VehicleSubModelInstance piece = index < pieces.size() ? pieces.get(index) : added();
        piece.init(model, null, null);
        piece.applyModelScriptScale(name);
        piece.object = holder;
        if (piece.tex == null) piece.tex = body.tex;
        return piece;
    }

    private VehicleSubModelInstance added() {
        VehicleSubModelInstance piece = new VehicleSubModelInstance();
        piece.setOwner(slot);
        piece.parent = body;
        piece.modelInfo = new BaseVehicle.ModelInfo();
        piece.modelInfo.wheelIndex = -1;
        body.sub.add(piece);
        slot.sub.add(piece);
        pieces.add(piece);
        return piece;
    }
}
