package rvfriends.normals;

import java.lang.invoke.MethodHandles;
import java.lang.invoke.VarHandle;
import java.util.List;
import zombie.core.skinnedmodel.model.ModelInstance;
import zombie.core.skinnedmodel.population.ClothingItem;
import zombie.core.skinnedmodel.visual.ItemVisual;
import zombie.core.textures.SmartTexture;
import zombie.core.textures.Texture;
import viewpoint.render.ModelDraws;

/** Writes each draw's map number into the spare high bits of the flags Viewpoint sends to the graphics card. */
final class DrawMarker {
    private static final int RECORD = 68, FLAGS = 55;

    private final MapStore maps = new MapStore();
    private final CostCheck cost = new CostCheck();
    private VarHandle drawn, instances, values, flags;

    void mark(Object sources, Object found) throws ReflectiveOperationException {
        if (drawn == null) {
            open(sources.getClass());
        }
        ModelDraws draws = (ModelDraws) found;
        Texture[] textures = (Texture[]) drawn.get(sources);
        ModelInstance[] models = (ModelInstance[]) instances.get(draws);
        float[] records = (float[]) values.get(draws);
        int[] own = (int[]) flags.get(draws);
        long began = System.nanoTime();
        boolean on = Settings.ON.get() && !cost.hidesMaps(began);
        int mapped = 0;
        for (int draw = 0; draw < draws.count(); draw++) {
            boolean spare = own[draw] >>> ShaderEdits.FLAG_SHIFT == 0;
            int map = on && spare ? maps.number(textureName(textures[draw], models[draw])) : 0;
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
        values = inDraws.findVarHandle(ModelDraws.class, "values", float[].class);
        flags = inDraws.findVarHandle(ModelDraws.class, "flags", int[].class);
        drawn = textures;
    }

    /** Worn and bloodied items are drawn with a texture mixed at run time, which has no name: the item's own art has. */
    private static String textureName(Texture texture, ModelInstance model) {
        if (texture != null && !(texture instanceof SmartTexture) && texture.getName() != null) {
            return texture.getName();
        }
        ItemVisual visual = model == null ? null : model.getItemVisual();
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
