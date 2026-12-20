package rvfbodymodel;

import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import zombie.characters.IsoGameCharacter;
import zombie.characters.IsoPlayer;
import zombie.characters.WornItems.WornItems;
import zombie.core.skinnedmodel.ModelManager;
import zombie.core.skinnedmodel.advancedanimation.AnimatedModel;
import zombie.core.skinnedmodel.animation.AnimationPlayer;
import zombie.core.skinnedmodel.model.Model;
import zombie.core.skinnedmodel.population.ClothingItem;
import zombie.inventory.InventoryItem;
import zombie.scripting.objects.ItemBodyLocation;

public final class Bodies {
    private static final String SCRIPT_PREFIX = "RVFBodyModel_";
    private static final String SHOD = "_Shod";
    private static final Map<String, String> chosenByPlayer = new ConcurrentHashMap<>();
    private static final Map<String, String> shownByPlayer = new ConcurrentHashMap<>();
    private static final Map<String, Model> loaded = new ConcurrentHashMap<>();
    private static final Map<String, Model> loadedShod = new ConcurrentHashMap<>();
    private static final Map<Model, Map<String, Float>> girthByModel = new ConcurrentHashMap<>();
    private static final Map<Model, String> bodyByModel = new ConcurrentHashMap<>();

    private Bodies() {
    }

    public static Model bodyFor(IsoGameCharacter chr, Model vanilla) {
        if (!(chr instanceof IsoPlayer player) || player.isAnimal()) return vanilla;
        String body = chosenByPlayer.get(nameOf(player));
        Model model = body == null ? null : modelFor(chr, body);
        return model != null ? model : vanilla;
    }

    public static Model modelFor(IsoGameCharacter chr, String body) {
        Model bare = body == null ? null : load(body);
        if (bare == null || !bare.isReady()) return null;
        Model shod = loadedShod.get(body);
        return shod != null && shod.isReady() && chr != null && wantsShod(chr) ? shod : bare;
    }

    static boolean wantsShod(IsoGameCharacter chr) {
        WornItems worn = chr.getWornItems();
        if (worn == null) return false;
        InventoryItem shoes = worn.getItem(ItemBodyLocation.SHOES);
        if (shoes != null) return painted(shoes, chr.isFemale());
        InventoryItem socks = worn.getItem(ItemBodyLocation.SOCKS);
        return socks != null && painted(socks, chr.isFemale());
    }

    private static boolean painted(InventoryItem item, boolean female) {
        ClothingItem clothing = item.getClothingItem();
        if (clothing == null) return false;
        String model = clothing.getModel(female);
        boolean textured = (clothing.baseTextures != null && !clothing.baseTextures.isEmpty())
            || (clothing.textureChoices != null && !clothing.textureChoices.isEmpty());
        return (model == null || model.isBlank()) && textured;
    }

    public static boolean choose(String username, String body) {
        String name = username == null ? "" : username;
        if (body == null || body.isEmpty()) {
            chosenByPlayer.remove(name);
            return shownByPlayer.remove(name) != null;
        }
        Model model = load(body);
        if (model == null || model.isFailure()) {
            chosenByPlayer.remove(name);
            return shownByPlayer.remove(name) != null;
        }
        chosenByPlayer.put(name, body);
        if (!model.isReady() || body.equals(shownByPlayer.get(name))) return false;
        shownByPlayer.put(name, body);
        return true;
    }

    public static boolean isKnown(String body) {
        return body != null && load(body) != null;
    }

    public static Model readyModel(String body) {
        Model model = body == null ? null : load(body);
        return model != null && model.isReady() ? model : null;
    }

    public static String shownFor(String username) {
        return shownByPlayer.get(username == null ? "" : username);
    }

    private static Model load(String body) {
        Model model = loaded.get(body);
        if (model != null) return model;
        model = register(body, SCRIPT_PREFIX + body);
        if (model == null) return null;
        loaded.put(body, model);
        Model shod = register(body, SCRIPT_PREFIX + body + SHOD);
        if (shod != null) loadedShod.put(body, shod);
        return model;
    }

    private static Model register(String body, String script) {
        if (zombie.scripting.ScriptManager.instance.getModelScript(script) == null) return null;
        Model model = ModelManager.instance.getLoadedModel(script);
        if (model == null) return null;
        bodyByModel.put(model, body);
        Map<String, Float> girth = Girth.forBody(body);
        if (girth != null) girthByModel.put(model, girth);
        return model;
    }

    public static String bodyOf(Model model) {
        return model == null ? null : bodyByModel.get(model);
    }

    public static Map<String, Float> girthOf(Model model) {
        return girthByModel.get(model);
    }

    public static String garment(String meshName, AnimationPlayer player) {
        String body = player == null ? null : bodyOf(player.getModel());
        if (body == null || Masks.held()) return meshName;
        return Garments.tag(meshName, body, Masks.hidden(Masks.itemFor(meshName)));
    }

    public static String staticItem(String meshName, AnimationPlayer player, String bone) {
        String body = player == null ? null : bodyOf(player.getModel());
        ClothingItem item = body == null ? null : Masks.itemFor(meshName);
        if (item == null) return meshName;
        return Garments.tagStatic(meshName, body, bone, Masks.hidden(item));
    }

    public static String previewStatic(AnimatedModel preview, String meshName, String bone) {
        return preview == null ? meshName : staticItem(meshName, preview.getAnimationPlayer(), bone);
    }

    private static String nameOf(IsoPlayer player) {
        String name = player.getUsername();
        return name == null ? "" : name;
    }
}
