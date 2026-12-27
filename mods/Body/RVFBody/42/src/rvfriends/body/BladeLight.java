package rvfriends.body;

import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import se.krka.kahlua.integration.annotations.LuaMethod;
import zombie.characters.IsoGameCharacter.TorchInfo;
import zombie.inventory.InventoryItem;

public final class BladeLight {
    private static final Map<String, float[]> COLOURS = new ConcurrentHashMap<>();

    public BladeLight() {
    }

    @LuaMethod(name = "RVFBody_lightColour", global = true)
    public static void colour(String itemType, double r, double g, double b) {
        COLOURS.put(itemType, new float[] {(float) r, (float) g, (float) b});
    }

    /** Forced by the game: every hand-held light has the same warm colour. */
    public static void tint(TorchInfo light, InventoryItem item) {
        float[] colour = item == null ? null : COLOURS.get(item.getFullType());
        if (colour == null) return;
        light.r = colour[0];
        light.g = colour[1];
        light.b = colour[2];
    }
}
