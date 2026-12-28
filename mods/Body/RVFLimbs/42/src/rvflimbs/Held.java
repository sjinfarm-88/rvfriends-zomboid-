package rvflimbs;

import java.util.Collections;
import java.util.Set;
import java.util.WeakHashMap;
import org.joml.Matrix4f;
import zombie.characters.IsoGameCharacter;
import zombie.core.skinnedmodel.model.ModelInstance;
import zombie.inventory.InventoryItem;
import zombie.inventory.types.HandWeapon;
import zombie.scripting.objects.ItemReplacement;
import zombie.scripting.objects.ModelAttachment;

/** What a lost hand would hold is drawn in the hand that is left. The item stays the primary or secondary one, so it still works. */
public final class Held {
    private static final String RIGHT = "Bip01_Prop1", LEFT = "Bip01_Prop2";
    private static final Set<IsoGameCharacter> swapped = Collections.synchronizedSet(Collections.newSetFromMap(new WeakHashMap<>()));

    private Held() {
    }

    public static String bone(ModelInstance body, String bone) {
        if (RIGHT.equals(bone) && onlyLost(body, "_R", "_L")) return LEFT;
        if (LEFT.equals(bone) && onlyLost(body, "_L", "_R")) return RIGHT;
        return bone;
    }

    public static ModelInstance weaponInLeft(IsoGameCharacter holder) {
        ModelInstance weapon = holder.primaryHandModel;
        return weapon != null && LEFT.equals(weapon.parentBoneName) && holder.getPrimaryHandItem() instanceof HandWeapon ? weapon : null;
    }

    /** A model's file can hold an entry for each hand that turns the model in it. A weapon the left hand uses as the right one would keeps the right hand's entry. */
    public static ModelAttachment entry(ModelInstance model, Object id, ModelAttachment entry) {
        if (!LEFT.equals(id) || model.character == null || weaponInLeft(model.character) != model) return entry;
        return model.modelScript == null ? null : model.modelScript.getAttachmentById(RIGHT);
    }

    public static Matrix4f placeInHand(ModelInstance weapon, boolean leftHand) {
        ModelAttachment entry = weapon == null || weapon.modelScript == null ? null : weapon.modelScript.getAttachmentById(leftHand ? LEFT : RIGHT);
        return entry == null ? new Matrix4f() : weapon.getAttachmentMatrix(entry, new Matrix4f());
    }

    public static ItemReplacement look(IsoGameCharacter holder, ModelInstance body, InventoryItem item, String bone, ItemReplacement look) {
        if (item == null || bone == null || bone.equals(bone(body, bone))) return look;
        swapped.add(holder);
        return RIGHT.equals(bone) ? item.getItemReplacementSecondHand() : item.getItemReplacementPrimaryHand();
    }

    /** The game clears the pose of the hand it thinks holds the item; one drawn in the other hand has set the other pose. */
    public static void letGo(IsoGameCharacter holder) {
        if (holder == null || !swapped.remove(holder)) return;
        holder.clearVariable("LeftHandMask");
        holder.clearVariable("RightHandMask");
    }

    private static boolean onlyLost(ModelInstance body, String lost, String left) {
        return Lost.cut(body, "Arm", lost) != Lost.Cut.NONE && Lost.cut(body, "Arm", left) == Lost.Cut.NONE;
    }
}
