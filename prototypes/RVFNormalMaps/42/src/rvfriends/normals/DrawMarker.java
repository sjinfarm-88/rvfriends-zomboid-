package rvfriends.normals;

import java.lang.invoke.MethodHandles;
import java.lang.invoke.VarHandle;
import java.util.List;
import zombie.characterTextures.CharacterSmartTexture;
import zombie.characterTextures.ItemSmartTexture;
import zombie.core.skinnedmodel.model.ItemModelRenderer;
import zombie.core.skinnedmodel.model.ModelInstance;
import zombie.core.skinnedmodel.population.ClothingItem;
import zombie.core.skinnedmodel.visual.HumanVisual;
import zombie.core.skinnedmodel.visual.IHumanVisual;
import zombie.core.skinnedmodel.visual.ItemVisual;
import zombie.core.textures.SmartTexture;
import zombie.core.textures.Texture;
import viewpoint.render.ModelDraws;

/** Writes each draw's map number into the spare high bits of the flags Viewpoint sends to the graphics card. */
final class DrawMarker {
    private static final int RECORD = 68, FLAGS = 55;

    private final MapStore maps = new MapStore();
    private final CostCheck cost = new CostCheck();
    private VarHandle drawn, instances, items, values, flags, lyingTexture;

    void mark(Object sources, Object found) throws ReflectiveOperationException {
        if (drawn == null) {
            open(sources.getClass());
        }
        ModelDraws draws = (ModelDraws) found;
        Texture[] textures = (Texture[]) drawn.get(sources);
        ModelInstance[] models = (ModelInstance[]) instances.get(draws);
        ItemModelRenderer[] lying = (ItemModelRenderer[]) items.get(draws);
        float[] records = (float[]) values.get(draws);
        int[] own = (int[]) flags.get(draws);
        long began = System.nanoTime();
        boolean on = Settings.ON.get() && !cost.hidesMaps(began);
        int mapped = 0;
        for (int draw = 0; draw < draws.count(); draw++) {
            boolean spare = own[draw] >>> ShaderEdits.FLAG_SHIFT == 0;
            int map = on && spare ? maps.number(textureName(textures[draw], models[draw], lying[draw])) : 0;
            records[draw * RECORD + FLAGS] = own[draw] | map << ShaderEdits.FLAG_SHIFT;
            mapped += map > 0 ? 1 : 0;
        }
        maps.uploadAndBind();
        cost.marked(mapped, System.nanoTime() - began);
    }

    private void open(Class<?> sources) throws ReflectiveOperationException {
        MethodHandles.Lookup inSources = MethodHandles.privateLookupIn(sources, MethodHandles.lookup());
        MethodHandles.Lookup inDraws = MethodHandles.privateLookupIn(ModelDraws.class, MethodHandles.lookup());
        VarHandle textures = inSources.findVarHandle(sources, "drawn", Texture[].class);
        instances = inDraws.findVarHandle(ModelDraws.class, "instances", ModelInstance[].class);
        items = inDraws.findVarHandle(ModelDraws.class, "items", ItemModelRenderer[].class);
        lyingTexture = MethodHandles.privateLookupIn(ItemModelRenderer.class, MethodHandles.lookup())
                .findVarHandle(ItemModelRenderer.class, "modelTextureName", String.class);
        values = inDraws.findVarHandle(ModelDraws.class, "values", float[].class);
        flags = inDraws.findVarHandle(ModelDraws.class, "flags", int[].class);
        drawn = textures;
    }

    /** Dyed, dirty and bloodied things are drawn with a texture mixed at run time, which has no name of its own. */
    private String textureName(Texture texture, ModelInstance model, ItemModelRenderer lying) {
        if (lying != null) {
            return (String) lyingTexture.get(lying);
        }
        if (texture == null || !(texture instanceof SmartTexture)) {
            return texture == null ? null : texture.getName();
        }
        if (texture instanceof ItemSmartTexture held && held.getTexName() != null) {
            return held.getTexName();
        }
        if (model == null) {
            return null;
        }
        if (texture instanceof CharacterSmartTexture) {
            HumanVisual body = model.character instanceof IHumanVisual person ? person.getHumanVisual() : null;
            return body == null ? null : "Body/" + body.getSkinTexture();
        }
        ItemVisual visual = model.getItemVisual();
        ClothingItem clothing = visual == null ? null : visual.getClothingItem();
        if (clothing == null) {
            return null;
        }
        String choice = at(clothing.textureChoices, visual.getTextureChoice());
        return choice != null ? choice : at(clothing.baseTextures, visual.getBaseTexture());
    }

    private static String at(List<String> names, int index) {
        return index >= 0 && index < names.size() ? names.get(index) : null;
    }
}
