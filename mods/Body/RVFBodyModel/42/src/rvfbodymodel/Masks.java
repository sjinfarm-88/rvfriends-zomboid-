package rvfbodymodel;

import java.util.ArrayDeque;
import java.util.List;
import java.util.Locale;
import zombie.characters.IsoGameCharacter;
import zombie.core.skinnedmodel.advancedanimation.AnimatedModel;
import zombie.core.skinnedmodel.population.ClothingItem;
import zombie.core.skinnedmodel.visual.IHumanVisual;

public final class Masks {
    private static final Object NONE = new Object();
    private static final Object HELD = new Object();
    private static final Object COVERED = new Object();
    private static final ThreadLocal<ArrayDeque<Object>> items = ThreadLocal.withInitial(ArrayDeque::new);
    private static final ThreadLocal<IHumanVisual> wearers = new ThreadLocal<>();

    private Masks() {
    }

    public static void enter(ClothingItem item, IsoGameCharacter wearer) {
        push(item, Heads.isHead(item) && Heads.covered(wearer));
        wearers.set(wearer instanceof IHumanVisual looks ? looks : null);
    }

    public static void enter(ClothingItem item, AnimatedModel preview) {
        push(item, Heads.isHead(item) && Heads.covered(preview));
        wearers.set(preview);
    }

    private static void push(ClothingItem item, boolean covered) {
        items.get().push(covered ? COVERED : item == null ? NONE : item);
    }

    public static void enterHeld() {
        items.get().push(HELD);
    }

    static boolean held() {
        return items.get().contains(HELD);
    }

    static boolean covered() {
        return items.get().peek() == COVERED;
    }

    public static void exit() {
        ArrayDeque<Object> stack = items.get();
        if (!stack.isEmpty()) stack.pop();
        wearers.remove();
    }

    /** Our separate head on whoever is being dressed, or null. */
    static String headWorn() {
        IHumanVisual wearer = wearers.get();
        return wearer == null ? null : Heads.wornOn(wearer.getHumanVisual());
    }

    static ClothingItem itemFor(String meshName) {
        Object top = items.get().peek();
        if (!(top instanceof ClothingItem item) || meshName == null) return null;
        String mesh = normal(meshName);
        for (String model : new String[]{item.maleModel, item.femaleModel, item.altMaleModel, item.altFemaleModel}) {
            if (model != null && !model.isBlank() && same(normal(model), mesh)) return item;
        }
        return null;
    }

    static int hidden(ClothingItem item) {
        if (item == null || item.masks == null || item.masks.isEmpty()) return 0;
        if (item.masksFolder != null && !item.masksFolder.equalsIgnoreCase(ClothingItem.s_masksFolderDefault)) return 0;
        return bits(item.masks);
    }

    static int bits(List<Integer> masks) {
        int out = 0;
        for (Integer m : masks) {
            if (m == null || m < 0 || m > 15) continue;
            if (m == 1) out |= (1 << 12) | (1 << 13);
            else if (m == 2) out |= (1 << 14) | (1 << 15);
            else out |= 1 << m;
        }
        return out;
    }

    static String normal(String name) {
        String s = name.replace('\\', '/').toLowerCase(Locale.ROOT);
        int bar = s.indexOf('|');
        return bar < 0 ? s : s.substring(0, bar);
    }

    private static boolean same(String a, String b) {
        return a.equals(b) || a.endsWith("/" + b) || b.endsWith("/" + a);
    }
}
