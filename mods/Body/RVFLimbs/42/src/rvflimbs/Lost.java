package rvflimbs;

import java.util.ArrayList;
import zombie.core.skinnedmodel.model.ModelInstance;
import zombie.core.skinnedmodel.visual.ItemVisual;

/** Which limbs a drawn character has lost, read from the stumps it wears, so it also holds for other players and the dead. */
public final class Lost {
    private static final String STUMP = "RVFLimbs.Worn_Stump";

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
}
