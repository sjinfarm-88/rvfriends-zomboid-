import java.lang.reflect.Constructor;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import org.lwjgl.util.vector.Matrix4f;
import rvflimbs.Held;
import zombie.asset.Asset;
import zombie.characters.IsoPlayer;
import zombie.core.skinnedmodel.ModelManager;
import zombie.core.skinnedmodel.advancedanimation.AnimatedModel;
import zombie.core.skinnedmodel.advancedanimation.AnimatedModel.AnimatedModelInstanceRenderData;
import zombie.core.skinnedmodel.animation.AnimationPlayer;
import zombie.core.skinnedmodel.model.Model;
import zombie.core.skinnedmodel.model.ModelInstance;
import zombie.core.skinnedmodel.model.SkinningData;
import zombie.core.skinnedmodel.visual.ItemVisual;
import zombie.core.skinnedmodel.visual.ItemVisuals;
import zombie.inventory.InventoryItem;
import zombie.scripting.ScriptBucketCollection;
import zombie.scripting.ScriptManager;
import zombie.scripting.objects.Item;
import zombie.scripting.objects.ItemBodyLocation;
import zombie.scripting.objects.ItemReplacement;

/** Drives the game's own drawing methods, so it fails on the plain game and passes on classes patched by PatchApplyCheck. */
public class DrawTest {
    private static final String[] BONES = { "Dummy01", "Bip01", "Bip01_Spine",
        "Bip01_L_UpperArm", "Bip01_L_Forearm", "Bip01_L_Hand", "Bip01_L_Finger0", "Bip01_Prop2",
        "Bip01_R_UpperArm", "Bip01_R_Forearm", "Bip01_R_Hand", "Bip01_R_Finger0", "Bip01_Prop1",
        "Bip01_L_Thigh", "Bip01_L_Calf", "Bip01_L_Foot", "Bip01_R_Thigh", "Bip01_R_Calf", "Bip01_R_Foot" };
    private static final int[] PARENTS = { -1, 0, 1, 2, 3, 4, 5, 5, 2, 8, 9, 10, 10, 1, 13, 14, 1, 16, 17 };
    private static final ItemReplacement LEFT = new ItemReplacement(), RIGHT = new ItemReplacement();
    private static final String GUN = "test_gun";

    private static int failed, passed;
    private static AnimationPlayer skeleton;
    private static Model body, gloveModel, gun;

    public static void main(String[] args) throws Exception {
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
        System.out.println("=== draw: " + passed + " passed, " + failed + " failed ===");
        System.exit(failed == 0 ? 0 : 1);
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
        Field state = Asset.class.getDeclaredField("priv");
        state.setAccessible(true);
        Constructor<?> made = state.getType().getDeclaredConstructor(Asset.class);
        made.setAccessible(true);
        state.set(model, made.newInstance(model));
        model.onCreated(Asset.State.READY);
        return model;
    }

    private static void script(String fullType, ItemBodyLocation place) throws Exception {
        Item item = new Item();
        item.setBodyLocation(place);
        Field items = ScriptManager.class.getDeclaredField("items");
        items.setAccessible(true);
        @SuppressWarnings("unchecked")
        ScriptBucketCollection<Item> scripts = (ScriptBucketCollection<Item>) items.get(ScriptManager.instance);
        scripts.getFullTypeToScriptMap().put(fullType, item);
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

    private static String held(String bone, String... ours) throws Exception {
        ModelInstance root = wearing(ours);
        Field map = ModelManager.class.getDeclaredField("modelMap");
        map.setAccessible(true);
        Method key = ModelManager.class.getDeclaredMethod("createModelKey", String.class, String.class, boolean.class, String.class);
        key.setAccessible(true);
        @SuppressWarnings("unchecked")
        Map<String, Model> models = (Map<String, Model>) map.get(ModelManager.instance);
        models.put((String) key.invoke(ModelManager.instance, GUN, GUN, true, null), gun);
        String world = ModelManager.instance.newStaticInstance(new ModelManager.ModelSlot(0, root, null), GUN, GUN, bone, null).parentBoneName;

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

    private static final class Holder extends IsoPlayer {
        private List<String> cleared;
        private ItemVisuals worn;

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
