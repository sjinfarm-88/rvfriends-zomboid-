package rvfbodymodel;

import java.lang.reflect.Field;
import java.util.List;
import zombie.core.skinnedmodel.ModelManager.ModelSlot;
import zombie.core.skinnedmodel.advancedanimation.AnimatedModel;
import zombie.core.skinnedmodel.model.ModelInstance;
import zombie.core.skinnedmodel.visual.ItemVisual;

/** Hair fades out at its edge, so the head below it has to be drawn first. The game draws hair before anything that is worn, and that shows a gray rim. */
public final class HeadFirst {
    private static Field previewed;

    private HeadFirst() {
    }

    public static void in(ModelSlot slot) {
        if (slot == null) return;
        in(slot.sub);
        if (slot.model != null) in(slot.model.sub);
    }

    public static void in(AnimatedModel preview) {
        try {
            if (previewed == null) {
                Field field = AnimatedModel.class.getDeclaredField("modelInstance");
                field.setAccessible(true);
                previewed = field;
            }
            if (previewed.get(preview) instanceof ModelInstance whole) in(whole.sub);
        } catch (ReflectiveOperationException | RuntimeException e) {
            System.out.println("[RVFBodyModel] the preview draws hair before the head: " + e);
        }
    }

    static void in(List<ModelInstance> parts) {
        int first = 0;
        for (int i = 0; i < parts.size(); i++) if (carriesHair(parts.get(i))) parts.add(first++, parts.remove(i));
    }

    private static boolean carriesHair(ModelInstance part) {
        ItemVisual visual = part.getItemVisual();
        String type = visual == null ? null : visual.getItemType();
        return type != null && (type.startsWith(Heads.ITEM_PREFIX) || type.startsWith(ElfEars.ITEM_PREFIX));
    }
}
