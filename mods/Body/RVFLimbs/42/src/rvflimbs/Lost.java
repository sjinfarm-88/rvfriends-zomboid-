package rvflimbs;

import java.util.ArrayList;
import zombie.characters.IsoGameCharacter;
import zombie.characters.IsoPlayer;
import zombie.core.skinnedmodel.advancedanimation.AnimatedModel;
import zombie.core.skinnedmodel.model.ModelInstance;
import zombie.core.skinnedmodel.visual.ItemVisual;
import zombie.core.skinnedmodel.visual.ItemVisuals;

/** Which limbs a drawn character has lost, read from the stumps it wears, so it also holds for other players and the dead. */
public final class Lost {
    private static final String STUMP = "RVFLimbs.Worn_Stump", NO_FOOT = "RVFLimbs.Worn_NoFoot";

    /** How much of a limb is gone. */
    public enum Cut { NONE, LOW, HIGH }

    private Lost() {
    }

    public static Cut cut(ModelInstance body, String limb, String side) {
        if (body == null) return Cut.NONE;
        ArrayList<ModelInstance> worn = body.sub;
        for (int i = 0; i < worn.size(); i++) {
            ItemVisual visual = worn.get(i).getItemVisual();
            String type = visual == null ? null : visual.getItemType();
            if (type == null || !type.startsWith(STUMP) || !type.startsWith(limb, STUMP.length()) || !type.endsWith(side)) continue;
            return type.startsWith("High", STUMP.length() + limb.length()) ? Cut.HIGH : Cut.LOW;
        }
        return Cut.NONE;
    }

    /** Under a long skirt a lost leg wears no stump, only a hidden piece without a model, which the drawn body doesn't list. */
    public static boolean footUnderSkirt(ModelInstance body, String side) {
        IsoPlayer wearer = wearerOf(body);
        if (wearer == null) return false;
        ItemVisuals worn = new ItemVisuals();
        wearer.getItemVisuals(worn);
        for (int i = 0; i < worn.size(); i++) {
            String type = worn.get(i).getItemType();
            if (type != null && type.startsWith(NO_FOOT) && type.endsWith(side)) return true;
        }
        return false;
    }

    private static IsoPlayer wearerOf(ModelInstance body) {
        if (body == null) return null;
        IsoGameCharacter wearer = body.character == null && body.getOwner() instanceof AnimatedModel preview ? preview.getCharacter() : body.character;
        return wearer instanceof IsoPlayer player ? player : null;
    }
}
