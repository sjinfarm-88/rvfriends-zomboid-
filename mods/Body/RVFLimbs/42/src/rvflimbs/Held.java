package rvflimbs;

import java.util.Collections;
import java.util.Set;
import java.util.WeakHashMap;
import zombie.characters.IsoGameCharacter;
import zombie.core.skinnedmodel.model.ModelInstance;
import zombie.inventory.InventoryItem;
import zombie.scripting.objects.ItemReplacement;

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
