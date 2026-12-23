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
import zombie.core.skinnedmodel.model.ModelMesh;
import zombie.core.skinnedmodel.population.ClothingItem;
import zombie.core.skinnedmodel.population.HairStyle;
import zombie.core.skinnedmodel.visual.HumanVisual;
import zombie.inventory.InventoryItem;
import zombie.scripting.ScriptManager;
import zombie.scripting.objects.AnimationsMesh;
import zombie.scripting.objects.ItemBodyLocation;
import zombie.scripting.objects.ModelScript;

public final class Bodies {
    private static final String SCRIPT_PREFIX = "RVFBodyModel_";
    private static final String SHOD = "_Shod";
    private static final Map<String, String> chosenByPlayer = new ConcurrentHashMap<>();
    private static final Map<String, String> shownByPlayer = new ConcurrentHashMap<>();
    private static final Map<String, Model> loaded = new ConcurrentHashMap<>();
    private static final Map<String, Model> loadedShod = new ConcurrentHashMap<>();
    private static final Map<Model, Map<String, Float>> girthByModel = new ConcurrentHashMap<>();
    private static final Map<Model, String> bodyByModel = new ConcurrentHashMap<>();
    private static final Map<Model, Model> foldedByModel = new ConcurrentHashMap<>();
    private static final Map<Model, Model> headlessByModel = new ConcurrentHashMap<>();
    private static final Map<Model, Model> plainByModel = new ConcurrentHashMap<>();
    private static final Map<Model, Source> sourceByModel = new ConcurrentHashMap<>();
    private static final Map<Model, Map<String, Model>> cutByModel = new ConcurrentHashMap<>();
    private static final Map<Model, Cut> cutOf = new ConcurrentHashMap<>();

    /** How a body with all its limbs was loaded, to load it again with a cut. */
    private record Source(ModelScript script, String body, Garments.Change change) {
    }

    private record Cut(Model whole, String cuts) {
    }

    private Bodies() {
    }

    public static Model bodyFor(IsoGameCharacter chr, Model vanilla) {
        if (!(chr instanceof IsoPlayer player) || player.isAnimal()) return vanilla;
        String body = chosenByPlayer.get(nameOf(player));
        Model model = body == null ? null : modelFor(chr, body);
        return model != null ? model : vanilla;
    }

    public static Model modelFor(IsoGameCharacter chr, String body) {
        return modelFor(body, chr == null ? null : chr.getWornItems(), chr != null && chr.isFemale(), chr instanceof IsoPlayer player ? player.getHumanVisual() : null);
    }

    static Model modelFor(String body, WornItems worn, boolean female, HumanVisual visual) {
        Model bare = body == null ? null : load(body);
        if (bare == null || !bare.isReady()) return null;
        Model shod = loadedShod.get(body);
        Model model = shod != null && shod.isReady() && wantsShod(worn, female) ? shod : bare;
        Model whole = visual == null ? model : withHead(model, visual);
        Model cut = cut(whole, Cuts.of(worn, visual, female));
        return cut.isReady() ? cut : whole;
    }

    /** What these looks show. Whoever has turned, or is down to the bones, goes back to the game's own body. */
    public static Model shown(Model model, HumanVisual visual) {
        if (model == null || !bodyByModel.containsKey(model)) return model;
        ModelManager game = ModelManager.instance;
        if (visual.isSkeleton()) return visual.isFemale() ? game.skeletonFemaleModel : game.skeletonMaleModel;
        if (visual.isZombie()) return visual.isFemale() ? game.femaleModel : game.maleModel;
        return asWorn(model, visual);
    }

    /** False while the version of this body that goes with the worn head, ears and limbs is still loading. */
    static boolean complete(Model model, WornItems worn, HumanVisual visual) {
        Model whole = whole(model), plain = plainByModel.getOrDefault(whole, whole);
        Model part = Heads.worn(visual) ? headlessByModel.get(plain) : ElfEars.worn(visual) ? foldedByModel.get(plain) : null;
        if (part != null && !part.isReady() && !part.isFailure()) return false;
        Model cut = cut(part == null || part.isFailure() ? plain : part, Cuts.of(worn, visual, visual.isFemale()));
        return cut.isReady() || cut.isFailure();
    }

    /** The same body with the head and ears that go with these looks. Limbs that are cut stay cut. */
    public static Model asWorn(Model model, HumanVisual visual) {
        if (model == null || !bodyByModel.containsKey(model)) return model;
        Model whole = withHead(whole(model), visual);
        Cut was = cutOf.get(model);
        Model cut = was == null ? null : cutByModel.getOrDefault(whole, Map.of()).get(was.cuts);
        return cut != null && cut.isReady() ? cut : whole;
    }

    private static Model whole(Model model) {
        Cut cut = cutOf.get(model);
        return cut == null ? model : cut.whole;
    }

    /** Starts loading the cut body when it is asked for the first time. */
    private static Model cut(Model whole, String cuts) {
        Source source = cuts.equals(Cuts.NONE) ? null : sourceByModel.get(whole);
        if (source == null) return whole;
        return cutByModel.computeIfAbsent(whole, m -> new ConcurrentHashMap<>()).computeIfAbsent(cuts, text -> {
            Model cut = again(source.script, Garments.tagCut(source.script.getMeshName(), source.body, source.change, text));
            if (cut == null) return whole;
            remember(cut, source.body);
            cutOf.put(cut, new Cut(whole, text));
            return cut;
        });
    }

    /** Without its own head while one of our heads is worn, or with its ears folded away under elf ears. */
    private static Model withHead(Model model, HumanVisual visual) {
        Model plain = plainByModel.getOrDefault(model, model);
        Model headless = headlessByModel.get(plain);
        if (headless != null && headless.isReady() && Heads.worn(visual)) return headless;
        Model folded = foldedByModel.get(plain);
        return folded != null && folded.isReady() && ElfEars.worn(visual) ? folded : plain;
    }

    /** True when one of our separate heads can sit on this body. */
    public static boolean takesHeads(String body) {
        return body != null && load(body) != null && Heads.has(body);
    }

    /** Our own skin picture while this visual shows one of our bodies. */
    public static String skinFor(HumanVisual visual, String gameSkin) {
        String body = bodyByModel.isEmpty() ? null : bodyOf(visual.getModel());
        return body == null ? gameSkin : Skins.forBody(body, gameSkin, Fallen.toneOf(visual));
    }

    private static boolean wantsShod(WornItems worn, boolean female) {
        if (worn == null) return false;
        InventoryItem shoes = worn.getItem(ItemBodyLocation.SHOES);
        if (shoes != null) return painted(shoes, female);
        InventoryItem socks = worn.getItem(ItemBodyLocation.SOCKS);
        return socks != null && painted(socks, female);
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
        ModelScript found = ScriptManager.instance.getModelScript(script);
        if (found == null) return null;
        Model model = ModelManager.instance.getLoadedModel(script);
        if (model == null) return null;
        remember(model, body);
        sourceByModel.put(model, new Source(found, body, null));
        registerChanged(found, model, body, Garments.Change.EARS_FOLDED, foldedByModel);
        registerChanged(found, model, body, Garments.Change.HEAD_LEFT_OUT, headlessByModel);
        return model;
    }

    private static void registerChanged(ModelScript script, Model plain, String body, Garments.Change change, Map<Model, Model> into) {
        Model changed = again(script, Garments.tagChanged(script.getMeshName(), body, change));
        if (changed == null) return;
        remember(changed, body);
        sourceByModel.put(changed, new Source(script, body, change));
        into.put(plain, changed);
        plainByModel.put(changed, plain);
    }

    private static Model again(ModelScript script, String meshName) {
        AnimationsMesh animations = script.animationsMesh == null ? null : ScriptManager.instance.getAnimationsMesh(script.animationsMesh);
        ModelMesh skeleton = animations == null ? null : animations.modelMesh;
        return meshName == null || skeleton == null ? null : ModelManager.instance.loadModel(meshName, script.getTextureName(), skeleton, script.getShaderName());
    }

    private static void remember(Model model, String body) {
        bodyByModel.put(model, body);
        Map<String, Float> girth = Girth.forBody(body);
        if (girth != null) girthByModel.put(model, girth);
    }

    public static String bodyOf(Model model) {
        return model == null ? null : bodyByModel.get(model);
    }

    public static Map<String, Float> girthOf(Model model) {
        return girthByModel.get(model);
    }

    public static String garment(String meshName, AnimationPlayer player) {
        String body = player == null ? null : bodyOf(player.getModel());
        if (Heads.isHead(meshName)) return head(meshName, body);
        if (body == null) {
            HairStyle games = Hair.onTheGamesBody(meshName);
            return games == null ? meshName : Masks.normal(games.model);
        }
        if (Masks.held()) return meshName;
        ClothingItem item = Masks.itemFor(meshName);
        String head = item == null ? null : Masks.headWorn();
        if (head != null && OwnFit.fitsHeads(meshName)) return Garments.tagOnHead(meshName, body, Masks.hidden(item), head);
        return Garments.tag(meshName, body, item != null ? Masks.hidden(item) : Hair.isOwn(meshName) ? Hair.HAIR | Garments.AS_MADE : Hair.isHair(meshName) ? Hair.HAIR : 0);
    }

    public static String picture(String meshName, String texture, AnimationPlayer player) {
        HairStyle games = player != null && bodyOf(player.getModel()) != null ? null : Hair.onTheGamesBody(meshName);
        return games == null ? texture : games.texture;
    }

    /** One of our heads goes on the wearer's neck. It stays away from bodies it does not fit and from under closed helmets. */
    private static String head(String meshName, String body) {
        String fitted = body == null || Masks.covered() ? null : Garments.tagChanged(meshName, body, Garments.Change.ON_THE_NECK);
        return fitted == null ? Garments.tagGone(meshName) : fitted;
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
