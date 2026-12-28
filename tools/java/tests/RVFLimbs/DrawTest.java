import java.lang.reflect.Constructor;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import org.lwjgl.util.vector.Matrix4f;
import rvflimbs.Held;
import zombie.asset.Asset;
import zombie.asset.AssetPath;
import zombie.characters.IsoPlayer;
import zombie.core.math.PZMath;
import zombie.core.skinnedmodel.ModelManager;
import zombie.core.skinnedmodel.advancedanimation.AnimatedModel;
import zombie.core.skinnedmodel.advancedanimation.AnimatedModel.AnimatedModelInstanceRenderData;
import zombie.core.skinnedmodel.animation.AnimationPlayer;
import zombie.core.skinnedmodel.model.CharacterMask;
import zombie.core.skinnedmodel.model.Model;
import zombie.core.skinnedmodel.model.ModelInstance;
import zombie.core.skinnedmodel.model.ModelInstanceTextureCreator;
import zombie.core.skinnedmodel.model.SkinningData;
import zombie.core.skinnedmodel.population.ClothingItem;
import zombie.core.skinnedmodel.visual.HumanVisual;
import zombie.core.skinnedmodel.visual.ItemVisual;
import zombie.core.skinnedmodel.visual.ItemVisuals;
import zombie.inventory.InventoryItem;
import zombie.inventory.types.HandWeapon;
import zombie.iso.Vector3;
import zombie.scripting.ScriptBucketCollection;
import zombie.scripting.ScriptManager;
import zombie.scripting.objects.Item;
import zombie.scripting.objects.ItemBodyLocation;
import zombie.scripting.objects.ItemReplacement;
import zombie.scripting.objects.ModelAttachment;
import zombie.scripting.objects.ModelScript;

/** Drives the game's own drawing methods, so it fails on the plain game and passes on classes patched by PatchApplyCheck. */
public class DrawTest {
    private static final String[] BONES = { "Dummy01", "Bip01", "Bip01_Spine",
        "Bip01_L_UpperArm", "Bip01_L_Forearm", "Bip01_L_Hand", "Bip01_L_Finger0", "Bip01_Prop2",
        "Bip01_R_UpperArm", "Bip01_R_Forearm", "Bip01_R_Hand", "Bip01_R_Finger0", "Bip01_Prop1",
        "Bip01_L_Thigh", "Bip01_L_Calf", "Bip01_L_Foot", "Bip01_R_Thigh", "Bip01_R_Calf", "Bip01_R_Foot" };
    private static final int[] PARENTS = { -1, 0, 1, 2, 3, 4, 5, 5, 2, 8, 9, 10, 10, 1, 13, 14, 1, 16, 17 };
    private static final ItemReplacement LEFT = new ItemReplacement(), RIGHT = new ItemReplacement();
    private static final String GUN = "test_gun";

    private static final String[] ARM_BONES = { "Dummy01", "Bip01", "Bip01_Neck",
        "Bip01_L_Clavicle", "Bip01_L_UpperArm", "Bip01_L_Forearm", "Bip01_L_Hand", "Bip01_L_Finger0", "Bip01_L_Finger1",
        "Bip01_R_Clavicle", "Bip01_R_UpperArm", "Bip01_R_Forearm", "Bip01_R_Hand", "Bip01_R_Finger0", "Bip01_R_Finger1", "Bip01_Prop1", "Bip01_Prop2" };
    private static final int[] ARM_PARENTS = { -1, 0, 1, 2, 3, 4, 5, 6, 6, 2, 9, 10, 11, 12, 12, 1, 1 };
    private static final float NEAR = 1.0E-4f;

    private static final float[] PISTOL_IN_LEFT = { -0.0338f, 0.0424f, 0, 90.0008f, 1.1964f, -90.0396f };
    private static float[][] turnsPerHand = { null, PISTOL_IN_LEFT };

    private static Set<String> aiming = Set.of();
    private static HandWeapon pistol;
    private static float away, seconds = 1;
    private static int failed, passed;
    private static AnimationPlayer skeleton, posedPlayer;
    private static org.joml.Matrix4f[] gamesPose;
    private static Model body, gloveModel, gun;

    public static void main(String[] args) throws Exception {
        pistol = bare(HandWeapon.class);
        aimedGun(true);
        twoHanded(false);
        body = model(BONES, PARENTS, false);
        String[] mixed = BONES.clone();
        int[] parents = new int[BONES.length];
        for (int i = 0; i < BONES.length; i++) mixed[i] = BONES[BONES.length - 1 - i];
        for (int i = 0; i < BONES.length; i++) parents[i] = PARENTS[BONES.length - 1 - i] < 0 ? -1 : BONES.length - 1 - PARENTS[BONES.length - 1 - i];
        gloveModel = model(mixed, parents, false);
        gun = model(BONES, PARENTS, true);
        skeleton = AnimationPlayer.alloc(body);
        if (!skeleton.isReady()) throw new IllegalStateException("no skeleton");
        for (int i = 0; i < BONES.length; i++) {
            Matrix4f at = skeleton.getModelTransformAt(i);
            at.setIdentity();
            at.m03 = i + 1;
            at.m13 = 10 * (i + 1);
            at.m23 = 100 * (i + 1);
        }
        script("Test.Gloves", ItemBodyLocation.HANDS);
        script("Test.Shoes", ItemBodyLocation.SHOES);
        script("Test.Shirt", ItemBodyLocation.SHIRT);

        same(folded("Test.Gloves"), "", "a whole body wears both gloves");
        same(folded("Test.Gloves", "StumpArm_L"), "L_Finger0>L_Forearm L_Forearm>L_Forearm L_Hand>L_Forearm Prop2>L_Forearm", "left arm lost: the left glove ends in the elbow, the right one stays");
        same(folded("Test.Gloves", "StumpArm_R"), "Prop1>R_Forearm R_Finger0>R_Forearm R_Forearm>R_Forearm R_Hand>R_Forearm", "right arm lost: the right glove goes");
        same(folded("Test.Gloves", "StumpArmHigh_L"), "L_Finger0>L_UpperArm L_Forearm>L_UpperArm L_Hand>L_UpperArm L_UpperArm>L_UpperArm Prop2>L_UpperArm", "cut above the elbow: it ends in the shoulder");
        same(folded("Test.Gloves", "HookArm_L", "HookHand_L"), "", "a fitted arm wears its glove");
        same(folded("Test.Gloves", "StumpLeg_L"), "", "a lost leg takes no glove");
        same(folded("Test.Shoes", "StumpLeg_R"), "R_Calf>R_Calf R_Foot>R_Calf", "right leg lost: the right shoe goes");
        same(folded("Test.Shoes", "StumpArm_R"), "", "a lost arm takes no shoe");
        same(folded("Test.Shoes", "NoFoot_R"), "R_Calf>R_Calf R_Foot>R_Calf", "under a long skirt no stump is worn: the shoe of the lost leg still goes");
        same(folded("Test.Shoes", "NoHand_R"), "", "a hidden hand takes no shoe");
        same(folded("Test.Shirt", "StumpArm_L"), "", "other clothes stay as they are");

        same(held("Bip01_Prop1"), "Bip01_Prop1", "a whole body holds the pistol in the right hand");
        same(held("Bip01_Prop1", "StumpArm_R"), "Bip01_Prop2", "right arm lost: the pistol is in the left hand");
        same(held("Bip01_Prop1", "StumpArmHigh_R"), "Bip01_Prop2", "also when it is cut high");
        same(held("Bip01_Prop2", "StumpArm_L"), "Bip01_Prop1", "left arm lost: the right hand holds it");
        same(held("Bip01_Prop2", "StumpArm_R"), "Bip01_Prop2", "the hand that is left keeps what it has");
        same(held("Bip01_Prop1", "StumpArm_R", "StumpArm_L"), "Bip01_Prop1", "no hand left: nothing to swap to");
        same(held("Bip01_Prop1", "HookArm_R", "HookHand_R"), "Bip01_Prop1", "a fitted arm holds things itself");
        same(held("Bip01_Head", "StumpArm_R"), "Bip01_Head", "a hat stays on the head");

        same(bagLook(), "right hand", "a whole body carries a bag in the hand the game says");
        same(bagLook("StumpArm_R"), "left hand, both poses cleared next time", "right arm lost: the bag looks like one in the left hand");
        same(bagLook("StumpArm_L"), "right hand", "left arm lost: the bag in the right hand stays");

        aiming = inUse("aims");
        same(gripped("StumpArm_R"), "gun on its line, left hand grips it", "right arm lost: the left hand aims the pistol");
        same(gripped("StumpArmHigh_R"), "gun on its line, left hand grips it", "also when it is cut high");
        same(gripped(), "as the game has it", "a whole body aims as ever");
        same(gripped("StumpArm_L"), "as the game has it", "left arm lost: the right hand aims as ever");
        same(gripped("HookArm_R", "HookHand_R"), "as the game has it", "a fitted right arm aims as ever");
        aiming = inUse("");
        same(gripped("StumpArm_R"), "held by its grip", "at rest the left hand holds the pistol by its grip");
        twoHanded(true);
        same(gripped("StumpArm_R"), "as the game has it", "a two-handed weapon at rest stays as the game has it");
        twoHanded(false);
        same(gripped("StumpArm_L"), "as the game has it", "left arm lost: at rest the right hand holds it as ever");
        aiming = inUse("swings");
        same(gripped("StumpArm_R"), "gun on its line, left hand grips it", "the shot itself is held the same way");
        aiming = Set.of("aims", "isLoading");
        same(gripped("StumpArm_R"), "mirror image of the right arm", "reloading: the left arm does what the right one would, on its own side");
        aiming = Set.of("aims", "shoves");
        same(gripped("StumpArm_R"), "mirror image of the right arm", "so does a shove");
        aimedGun(false);
        aiming = inUse("aims");
        same(gripped("StumpArm_R"), "mirror image of the right arm", "so does a bat held ready");
        aiming = inUse("swings");
        same(gripped("StumpArm_R"), "mirror image of the right arm", "and a swing");
        same(gripped("StumpArm_L"), "as the game has it", "left arm lost: the right arm swings as ever");
        aimedGun(true);
        aiming = inUse("aims");
        away = 0.3f;
        same(gripped("StumpArm_R"), "gun moved to the hand, left hand grips it", "out of the left arm's reach the pistol comes to the hand");
        away = 0;
        seconds = 0.05f;
        same(gripped("StumpArm_R"), "on the way", "the hand takes the pistol in a moment, not in one jump");
        seconds = 1;
        turnsPerHand = new float[][] { null, null };
        same(gripped("StumpArm_R"), "gun on its line, left hand grips it", "a weapon whose file says nothing about hands is aimed the same");
        turnsPerHand = new float[][] { { 0.01f, 0.02f, 0, 0, 90, 0 }, PISTOL_IN_LEFT };
        same(gripped("StumpArm_R"), "gun on its line, left hand grips it", "so is one with an entry for each hand");
        twoHanded(true);
        aiming = inUse("");
        same(gripped("StumpArm_R"), "as the game has it", "and at rest a two-handed one with both entries stays as the game has it");
        clothesAreCut();
        System.out.println("=== draw: " + passed + " passed, " + failed + " failed ===");
        System.exit(failed == 0 ? 0 : 1);
    }

    private static void clothesAreCut() throws Exception {
        String own = "media/textures/Clothes/JacketPadded/Masks_Down", skin = "media/textures/Body/Masks", ends = "media/textures/Clothes/RVFLimbs/Masks/Half_LAH";
        ItemVisual jacket = cloth("Test.Jacket", true, own, own, 3, 5, 12, 13, 14), suit = cloth("Test.Suit", true, skin, skin, 3, 4, 5, 6, 7, 8, 9, 10), vest = cloth("Test.Vest", true, skin, skin, 12, 13);
        ItemVisual shirt = cloth("Test.Shirt", false, skin, skin, 12, 13), socks = cloth("Test.Socks", false, skin, skin), poncho = cloth("Test.Poncho", true, "none", own, 12);
        ItemVisual gloves = cloth("Test.Gloves", true, skin, skin, 4, 6), painted = cloth("Test.PaintedGloves", false, skin, skin, 4, 6), shoes = cloth("Test.Shoes", true, skin, skin, 8, 10);
        ItemVisual noHand = cloth("RVFLimbs.Worn_NoHand_L", false, "none", skin, 4), noFoot = cloth("RVFLimbs.Worn_NoFoot_R", false, "none", skin, 10), over = cloth("RVFLimbs.Worn_Over_LAH", false, "none", ends, 4);

        same(cut(jacket, jacket), "whole", "a jacket with nothing over it is drawn whole");
        same(cut(jacket, jacket, noHand), "whole", "also beside a lost hand, so the holes in its own masks stay unused");
        same(cut(jacket, jacket, noHand, noFoot), "whole", "and beside a lost hand and foot");
        same(cut(jacket, shirt, socks, jacket, gloves, noHand), "without LeftHand RightHand by " + own, "gloves over it still cut it as the game does");
        same(cut(vest, vest, over), "whole", "a vest beside a high arm stump is drawn whole");
        same(cut(vest, vest, poncho, over), "without Chest by " + own, "what is worn over the vest still cuts it, by its own masks");
        String legEnds = "media/textures/Clothes/RVFLimbs/Masks/Half_LLH";
        ItemVisual shorts = cloth("Test.Shorts", true, skin, skin, 14, 15), leggings = cloth("Test.Leggings", false, skin, skin, 7, 9), overLeg = cloth("RVFLimbs.Worn_Over_LLH", false, "none", legEnds, 8);
        same(cut(shorts, leggings, shorts, overLeg), "whole", "shorts over a high leg stump keep their hem");
        same(cut(shorts, leggings, shorts, shirt, overLeg), "without Chest Waist by " + skin, "under a shirt they are cut by the common masks, not by our picture of the stump");
        same(cut(leggings, leggings, shorts, overLeg), "without LeftFoot Belt Crotch by " + legEnds, "painted leggings under them end with the skin");
        same(cut(suit, suit, noHand), "without LeftHand by " + skin, "a suit with hands of its own loses the empty one");
        same(cut(shirt, shirt, over), "without LeftHand by " + ends, "a painted sleeve ends with the skin");
        same(cut(shirt, shirt, vest, over), "without LeftHand Chest Waist by " + ends, "also under a vest");
        same(cut(painted, painted, noHand), "without LeftHand by " + skin, "a painted glove goes from the lost hand");
        same(cut(socks, socks, shoes, noFoot), "without LeftFoot RightFoot by " + skin, "a painted sock stays under its shoe");
        same(cut(socks, socks, noFoot), "without RightFoot by " + skin, "and goes from the lost foot");
        same(cut(gloves, gloves, noHand), "without LeftHand by " + skin, "a glove with a model goes from the lost hand");
        same(cut(shoes, shoes, jacket, noFoot), "without LeftArm RightArm RightFoot Chest Waist Belt by " + own, "so does a shoe from the lost foot");
        same(cut(null, jacket, noHand), "without LeftArm LeftHand RightArm Chest Waist Belt by " + own, "the skin of the lost hand stays away");
    }

    private static ItemVisual cloth(String fullType, boolean hasModel, String masks, String masksUnder, Integer... parts) throws Exception {
        ClothingItem cloth = new ClothingItem(new AssetPath(fullType), null);
        cloth.maleModel = cloth.femaleModel = hasModel ? "a model" : "";
        cloth.masksFolder = masks;
        cloth.underlayMasksFolder = masksUnder;
        cloth.masks.addAll(List.of(parts));
        cloth.baseTextures.add("empty");
        cloth.textureChoices.add("empty");
        ready(cloth);
        script(fullType, fullType.endsWith("Gloves") ? ItemBodyLocation.HANDS : fullType.endsWith("Shoes") ? ItemBodyLocation.SHOES : ItemBodyLocation.JACKET).setClothingItemAsset(cloth);
        ItemVisual visual = new ItemVisual();
        visual.setItemType(fullType);
        return visual;
    }

    private static String cut(ItemVisual asked, ItemVisual... worn) throws Exception {
        ModelInstance root = new ModelInstance();
        ItemVisuals all = new ItemVisuals();
        for (ItemVisual visual : worn) {
            all.add(visual);
            if (!visual.getClothingItem().hasModel()) continue;
            ModelInstance piece = new ModelInstance();
            piece.setItemVisual(visual);
            root.sub.add(piece);
        }
        ModelInstanceTextureCreator creator = ModelInstanceTextureCreator.alloc();
        HumanVisual look = new HumanVisual(bare(Holder.class));
        look.setSkinTextureName("skin");
        creator.init(look, all, root);
        Object drawn = read(creator, "chrData");
        List<?> pieces = (List<?>) read(creator, "itemData");
        if (asked != null) drawn = pieces.get(worn.length - 1 - List.of(worn).indexOf(asked));
        CharacterMask mask = (CharacterMask) read(drawn, "mask");
        if (mask.isAllVisible()) return "whole";
        List<String> gone = new ArrayList<>();
        for (CharacterMask.Part part : CharacterMask.Part.leaves()) if (!mask.isPartVisible(part)) gone.add(part.toString());
        return "without " + String.join(" ", gone) + " by " + read(drawn, "maskFolder");
    }

    private static Object read(Object of, String name) throws Exception {
        Field field = of.getClass().getDeclaredField(name);
        field.setAccessible(true);
        return field.get(of);
    }

    private static <T> T bare(Class<T> type) throws Exception {
        Field unsafe = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
        unsafe.setAccessible(true);
        return type.cast(((sun.misc.Unsafe) unsafe.get(null)).allocateInstance(type));
    }

    private static Model model(String[] bones, int[] parents, boolean isStatic) throws Exception {
        Model model = bare(Model.class);
        List<Matrix4f> still = new ArrayList<>();
        List<Integer> hierarchy = new ArrayList<>();
        HashMap<String, Integer> index = new HashMap<>();
        for (int i = 0; i < bones.length; i++) {
            still.add(new Matrix4f());
            hierarchy.add(parents[i]);
            index.put(bones[i], i);
        }
        model.isStatic = isStatic;
        model.tag = new SkinningData(new HashMap<>(), still, still, still, hierarchy, index);
        ready(model);
        return model;
    }

    private static void ready(Asset asset) throws Exception {
        Field state = Asset.class.getDeclaredField("priv");
        state.setAccessible(true);
        Constructor<?> made = state.getType().getDeclaredConstructor(Asset.class);
        made.setAccessible(true);
        state.set(asset, made.newInstance(asset));
        asset.onCreated(Asset.State.READY);
    }

    private static Item script(String fullType, ItemBodyLocation place) throws Exception {
        Item item = new Item();
        item.setBodyLocation(place);
        Field items = ScriptManager.class.getDeclaredField("items");
        items.setAccessible(true);
        @SuppressWarnings("unchecked")
        ScriptBucketCollection<Item> scripts = (ScriptBucketCollection<Item>) items.get(ScriptManager.instance);
        scripts.getFullTypeToScriptMap().put(fullType, item);
        return item;
    }

    private static ModelInstance wearing(String... ours) throws Exception {
        ModelInstance root = new ModelInstance();
        root.model = body;
        root.animPlayer = skeleton;
        Holder wearer = bare(Holder.class);
        wearer.worn = new ItemVisuals();
        root.character = wearer;
        for (String type : ours) {
            boolean hasModel = !type.startsWith("No");
            ItemVisual visual = add(root, body, "RVFLimbs.Worn_" + type).getItemVisual();
            wearer.worn.add(visual);
            if (!hasModel) root.sub.remove(root.sub.size() - 1);
        }
        return root;
    }

    private static ModelInstance add(ModelInstance root, Model model, String fullType) {
        ModelInstance piece = new ModelInstance();
        ItemVisual visual = new ItemVisual();
        visual.setItemType(fullType);
        piece.model = model;
        piece.animPlayer = skeleton;
        piece.matrixModel = root;
        piece.setItemVisual(visual);
        root.sub.add(piece);
        return piece;
    }

    private static String folded(String fullType, String... ours) throws Exception {
        AnimatedModelInstanceRenderData drawn = new AnimatedModelInstanceRenderData();
        drawn.modelInstance = add(wearing(ours), gloveModel, fullType);
        skeleton.UpdateSkinTransforms();
        drawn.initMatrixPalette();
        Map<String, Integer> index = ((SkinningData) gloveModel.tag).boneIndices;
        List<String> out = new ArrayList<>();
        for (String bone : BONES) {
            float[] m = new float[16];
            drawn.matrixPalette.get(index.get(bone) * 16, m);
            float x = 0.3f * m[0] - 2 * m[1] + 5 * m[2] + m[3], y = 0.3f * m[4] - 2 * m[5] + 5 * m[6] + m[7], z = 0.3f * m[8] - 2 * m[9] + 5 * m[10] + m[11];
            for (int i = 0; i < BONES.length; i++)
                if (x == i + 1 && y == 10 * (i + 1) && z == 100 * (i + 1)) out.add(bone.substring(6) + ">" + BONES[i].substring(6));
        }
        out.sort(null);
        return String.join(" ", out);
    }

    private static void loadGun() throws Exception {
        Field map = ModelManager.class.getDeclaredField("modelMap");
        map.setAccessible(true);
        Method key = ModelManager.class.getDeclaredMethod("createModelKey", String.class, String.class, boolean.class, String.class);
        key.setAccessible(true);
        @SuppressWarnings("unchecked")
        Map<String, Model> models = (Map<String, Model>) map.get(ModelManager.instance);
        models.put((String) key.invoke(ModelManager.instance, GUN, GUN, true, null), gun);
    }

    private static ModelInstance heldModel(ModelInstance root, String bone) {
        return ModelManager.instance.newStaticInstance(new ModelManager.ModelSlot(0, root, root.character), GUN, GUN, bone, null);
    }

    private static ModelScript weaponFile(float[]... turnsPerHand) {
        ModelScript file = new ModelScript();
        for (int hand = 0; hand < turnsPerHand.length; hand++) {
            float[] t = turnsPerHand[hand];
            if (t == null) continue;
            ModelAttachment entry = new ModelAttachment("Bip01_Prop" + (hand + 1));
            entry.getOffset().set(t[0], t[1], t[2]);
            entry.getRotate().set(t[3], t[4], t[5]);
            file.addAttachment(entry);
        }
        return file;
    }

    private static org.joml.Matrix4f drawn(ModelInstance root, ModelInstance weapon) {
        AnimatedModelInstanceRenderData whole = new AnimatedModelInstanceRenderData(), piece = new AnimatedModelInstanceRenderData();
        whole.modelInstance = root;
        whole.xfrm.identity();
        piece.modelInstance = weapon;
        piece.transformToParent(whole);
        return new org.joml.Matrix4f(piece.xfrm).transpose();
    }

    private static boolean flashesAtTheMuzzle(ModelInstance weapon, org.joml.Matrix4f drawn) {
        ModelAttachment muzzle = new ModelAttachment("muzzle"), hand = weapon.modelScript.getAttachmentById("Bip01_Prop1");
        muzzle.getOffset().set(0, 0.1443f, -0.0279f);
        org.joml.Matrix4f bone = hand == null ? drawn : new org.joml.Matrix4f(drawn).mul(weapon.getAttachmentMatrix(hand, new org.joml.Matrix4f()).invert());
        org.joml.Vector3f tip = bone.transformPosition(new org.joml.Vector3f(muzzle.getOffset()));
        Vector3 flash = new Vector3(), way = new Vector3(), wanted = new Vector3(tip.x, tip.y, tip.z);
        weapon.getAttachmentWorldPosition(muzzle, 0, flash, way);
        Model.vectorToWorldCoords(0, 0, 0, 0, wanted);
        return Math.abs(flash.x - wanted.x) + Math.abs(flash.y - wanted.y) + Math.abs(flash.z - wanted.z) < NEAR;
    }

    private static String held(String bone, String... ours) throws Exception {
        ModelInstance root = wearing(ours);
        loadGun();
        String world = heldModel(root, bone).parentBoneName;

        AnimatedModel preview = bare(AnimatedModel.class);
        Field shown = AnimatedModel.class.getDeclaredField("modelInstance");
        shown.setAccessible(true);
        shown.set(preview, root);
        Method addStatic = AnimatedModel.class.getDeclaredMethod("addStatic", String.class, String.class, String.class, String.class);
        addStatic.setAccessible(true);
        String inventory = ((ModelInstance) addStatic.invoke(preview, GUN, GUN, bone, null)).parentBoneName;
        return world.equals(inventory) ? world : world + ", in the inventory " + inventory;
    }

    private static final class Bag extends InventoryItem {
        private Bag() {
            super(null, null, null, (String) null);
        }

        @Override
        public ItemReplacement getItemReplacementPrimaryHand() {
            return RIGHT;
        }

        @Override
        public ItemReplacement getItemReplacementSecondHand() {
            return LEFT;
        }
    }

    private static Set<String> inUse(String what) {
        return Set.of(what);
    }

    private static void aimedGun(boolean yes) throws Exception {
        Field aimed = HandWeapon.class.getDeclaredField("isAimedFirearm");
        aimed.setAccessible(true);
        aimed.setBoolean(pistol, yes);
    }

    private static void twoHanded(boolean yes) throws Exception {
        Item script = new Item();
        script.twoHandWeapon = yes;
        Field of = InventoryItem.class.getDeclaredField("scriptItem");
        of.setAccessible(true);
        of.set(pistol, script);
    }

    private static Matrix4f bone(float[] at, float[] to, float roll) {
        org.joml.Vector3f x = new org.joml.Vector3f(to).sub(at[0], at[1], at[2]).normalize(), y = new org.joml.Vector3f(0, 1, 0.2f);
        org.joml.Vector3f z = new org.joml.Vector3f(x).cross(y).normalize();
        z.cross(x, y);
        org.joml.Matrix4f m = new org.joml.Matrix4f().set(x.x, x.y, x.z, 0, y.x, y.y, y.z, 0, z.x, z.y, z.z, 0, at[0], at[1], at[2], 1).rotateX(roll);
        return PZMath.convertMatrix(m.transpose(), new Matrix4f());
    }

    private static Matrix4f barrelAlongY(Matrix4f gun) {
        org.joml.Matrix4f axes = new org.joml.Matrix4f(0, 0, 1, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1);
        return PZMath.convertMatrix(PZMath.convertMatrix(gun, new org.joml.Matrix4f()).transpose().mul(axes).transpose(), new Matrix4f());
    }

    private static org.joml.Matrix4f placed(AnimationPlayer player, String bone) {
        return PZMath.convertMatrix(player.getModelTransformAt(player.getSkinningBoneIndex(bone, -1)), new org.joml.Matrix4f()).transpose();
    }

    private static String gripped(String... ours) throws Exception {
        String seen = posed(ours);
        Field first = AnimationPlayer.class.getDeclaredField("boneTransformsNeedFirstFrame");
        first.setAccessible(true);
        first.setBoolean(posedPlayer, false);
        Method nextFrame = AnimationPlayer.class.getDeclaredMethod("updateMultiTrackBoneTransforms", float.class);
        nextFrame.setAccessible(true);
        nextFrame.invoke(posedPlayer, seconds);
        for (int i = 0; i < ARM_BONES.length; i++)
            if (!local(posedPlayer, i).equals(gamesPose[i], NEAR)) return seen + ", but the next frame is mixed with our " + ARM_BONES[i];
        return seen;
    }

    private static org.joml.Matrix4f local(AnimationPlayer player, int bone) {
        return PZMath.convertMatrix(player.getBoneTransform(bone, new Matrix4f()), new org.joml.Matrix4f());
    }

    private static String posed(String... ours) throws Exception {
        AnimationPlayer player = AnimationPlayer.alloc(model(ARM_BONES, ARM_PARENTS, false));
        float[] shoulderR = { -0.1f, 0.75f, 0 }, elbowR = { -0.13f, 0.68f, 0.11f }, wristR = { -0.03f, 0.72f, 0.2f }, tipR = { 0, 0.72f, 0.26f };
        float[] shoulderL = { 0.1f, 0.75f, 0 }, elbowL = { 0.13f, 0.67f, 0.1f }, wristL = { 0.05f, 0.7f, 0.2f }, tipL = { 0.03f, 0.7f, 0.26f };
        float[] neck = { 0, 0.78f, 0 };
        float[] gun = { -0.02f, 0.72f, 0.22f }, muzzle = { -0.02f, 0.72f + 0.02f, 0.4f };
        for (float[] at : new float[][] { shoulderR, elbowR, wristR, tipR, gun, muzzle }) at[0] -= away;
        Matrix4f still = new Matrix4f();
        Matrix4f[] pose = { still, still, still, bone(neck, shoulderL, 0.2f), bone(shoulderL, elbowL, 0.3f), bone(elbowL, wristL, 0.7f), bone(wristL, tipL, 1.1f), bone(tipL, gun, 0.4f), bone(tipL, gun, 0.2f),
            bone(neck, shoulderR, 0.5f), bone(shoulderR, elbowR, -0.4f), bone(elbowR, wristR, 0.5f), bone(wristR, tipR, 0.9f), bone(tipR, muzzle, 0.3f), bone(tipR, muzzle, 0.6f), barrelAlongY(bone(gun, muzzle, 0.1f)), bone(elbowL, shoulderL, 0.8f) };
        for (int i = 0; i < pose.length; i++) {
            Matrix4f parent = ARM_PARENTS[i] < 0 ? still : pose[ARM_PARENTS[i]];
            player.boneTransforms[i].set(Matrix4f.mul(pose[i], Matrix4f.invert(parent, null), null));
        }
        posedPlayer = player;
        gamesPose = new org.joml.Matrix4f[pose.length];
        for (int i = 0; i < pose.length; i++) gamesPose[i] = local(player, i);
        Field delta = AnimationPlayer.class.getDeclaredField("boneTransformsTimeDelta");
        delta.setAccessible(true);
        delta.setFloat(player, seconds);
        ModelInstance root = wearing(ours);
        Holder wearer = (Holder) root.character;
        wearer.body = root;
        root.animPlayer = player;
        loadGun();
        ModelInstance weapon = heldModel(root, "Bip01_Prop1");
        weapon.modelScript = weaponFile(turnsPerHand);
        wearer.primaryHandModel = weapon;
        player.setIsoGameCharacter(wearer);
        for (String step : new String[] { "applyBoneReParenting", "updateModelTransforms" }) {
            Method run = AnimationPlayer.class.getDeclaredMethod(step);
            run.setAccessible(true);
            run.invoke(player);
        }

        for (int i = 0; i < pose.length; i++) {
            org.joml.Matrix4f now = placed(player, ARM_BONES[i]), was = PZMath.convertMatrix(pose[i], new org.joml.Matrix4f()).transpose();
            boolean mayMove = ARM_BONES[i].startsWith("Bip01_L_") || ARM_BONES[i].equals("Bip01_Prop2");
            if (!mayMove && !now.equals(was, NEAR)) return ARM_BONES[i] + " moved";
            if (Math.abs(now.determinant() - 1) > NEAR) return ARM_BONES[i] + " is stretched or inside out";
        }
        float upper = distance(player, "Bip01_L_UpperArm", "Bip01_L_Forearm"), fore = distance(player, "Bip01_L_Forearm", "Bip01_L_Hand");
        if (Math.abs(upper - apart(shoulderL, elbowL)) > NEAR || Math.abs(fore - apart(elbowL, wristL)) > NEAR) return "the arm changed its length";
        org.joml.Matrix4f held = drawn(root, weapon), aimed = placed(player, "Bip01_Prop1").mul(entry(0)), stray = PZMath.convertMatrix(pose[pose.length - 1], new org.joml.Matrix4f()).transpose().mul(entry(1));
        if (!flashesAtTheMuzzle(weapon, held)) return "the shot flashes beside the muzzle";
        if (isMirrored(player, held)) return "mirror image of the right arm";
        if (!new org.joml.Vector3f(shoulderL).equals(placed(player, "Bip01_L_UpperArm").getTranslation(new org.joml.Vector3f()), NEAR)) return "the shoulder moved";
        if (held.equals(stray, NEAR) || held.equals(aimed, NEAR) && !weapon.parentBoneName.equals("Bip01_Prop2")) return "as the game has it";
        if (!heldLikeTheRightHand(player, held)) return "on the way";
        int leftHand = List.of(ARM_BONES).indexOf("Bip01_L_Hand");
        if (placed(player, "Bip01_L_Hand").equals(PZMath.convertMatrix(pose[leftHand], new org.joml.Matrix4f()).transpose(), NEAR)) return "held by its grip";
        org.joml.Vector3f wrist = placed(player, "Bip01_L_Hand").getTranslation(new org.joml.Vector3f()), elbow = placed(player, "Bip01_L_Forearm").getTranslation(new org.joml.Vector3f());
        if (elbowSide(shoulderL, elbowL, wrist).dot(elbowSide(shoulderL, new float[] { elbow.x, elbow.y, elbow.z }, wrist)) < 0.999f) return "the elbow left its side";
        boolean turned = !new org.joml.Matrix4f(held).setTranslation(0, 0, 0).equals(new org.joml.Matrix4f(aimed).setTranslation(0, 0, 0), NEAR);
        return (turned ? "gun turned" : held.equals(aimed, NEAR) ? "gun on its line" : "gun moved to the hand") + ", left hand grips it";
    }

    private static org.joml.Matrix4f entry(int hand) {
        float[] t = turnsPerHand[hand];
        if (t == null) return new org.joml.Matrix4f();
        return new org.joml.Matrix4f().translation(t[0], t[1], t[2]).rotateXYZ((float) Math.toRadians(t[3]), (float) Math.toRadians(t[4]), (float) Math.toRadians(t[5]));
    }

    private static boolean heldLikeTheRightHand(AnimationPlayer player, org.joml.Matrix4f held) {
        org.joml.Matrix4f right = placed(player, "Bip01_Prop1").mul(entry(0)).invert().mul(placed(player, "Bip01_R_Hand"));
        org.joml.Matrix4f mirrored = new org.joml.Matrix4f().scaling(-1, 1, 1).mul(right).scale(1, -1, 1);
        return new org.joml.Matrix4f(held).invert().mul(placed(player, "Bip01_L_Hand")).equals(mirrored, NEAR);
    }

    private static org.joml.Vector3f elbowSide(float[] shoulder, float[] elbow, org.joml.Vector3f wrist) {
        org.joml.Vector3f way = new org.joml.Vector3f(wrist).sub(shoulder[0], shoulder[1], shoulder[2]);
        return way.cross(new org.joml.Vector3f(elbow).sub(shoulder[0], shoulder[1], shoulder[2])).normalize();
    }

    private static boolean isMirrored(AnimationPlayer player, org.joml.Matrix4f held) {
        org.joml.Matrix4f chest = placed(player, "Bip01_Neck");
        org.joml.Matrix4f mirror = new org.joml.Matrix4f(chest).scale(1, -1, 1).mul(chest.invert());
        for (String bone : ARM_BONES) {
            if (!bone.startsWith("Bip01_R_")) continue;
            org.joml.Matrix4f wanted = new org.joml.Matrix4f(mirror).mul(placed(player, bone)).scale(1, -1, 1), got = placed(player, bone.replace("_R_", "_L_"));
            if (!got.setTranslation(0, 0, 0).equals(wanted.setTranslation(0, 0, 0), NEAR)) return false;
        }
        return heldLikeTheRightHand(player, held);
    }

    private static float distance(AnimationPlayer player, String a, String b) {
        return placed(player, a).getTranslation(new org.joml.Vector3f()).distance(placed(player, b).getTranslation(new org.joml.Vector3f()));
    }

    private static float apart(float[] a, float[] b) {
        return new org.joml.Vector3f(a).distance(new org.joml.Vector3f(b));
    }

    private static final class Holder extends IsoPlayer {
        private List<String> cleared;
        private ItemVisuals worn;
        private ModelInstance body;

        @Override
        public ModelInstance getModelInstance() {
            return body;
        }

        @Override
        public InventoryItem getPrimaryHandItem() {
            return pistol;
        }

        @Override
        public boolean isAiming() {
            return aiming.contains("aims");
        }

        @Override
        public boolean isPerformingAttackAnimation() {
            return aiming.contains("swings");
        }

        @Override
        public boolean isPerformingShoveAnimation() {
            return aiming.contains("shoves");
        }

        @Override
        public boolean getVariableBoolean(String key) {
            return aiming.contains(key);
        }

        private Holder() {
            super(null);
        }

        @Override
        public void getItemVisuals(ItemVisuals visuals) {
            visuals.clear();
            visuals.addAll(worn);
        }

        @Override
        public void clearVariable(String key) {
            cleared.add(key);
        }
    }

    private static String bagLook(String... ours) throws Exception {
        Bag bag = bare(Bag.class);
        Holder holder = bare(Holder.class);
        holder.cleared = new ArrayList<>();
        ItemReplacement look = Held.look(holder, wearing(ours), bag, "Bip01_Prop1", RIGHT);
        Held.letGo(holder);
        return (look == LEFT ? "left hand" : "right hand") + (holder.cleared.equals(List.of("LeftHandMask", "RightHandMask")) ? ", both poses cleared next time" : "");
    }

    private static void same(String got, String want, String what) {
        boolean ok = got.equals(want);
        if (ok) passed++; else failed++;
        System.out.println((ok ? "ok    " : "FAIL  ") + what + (ok ? "" : ": got " + got + ", want " + want));
    }
}
