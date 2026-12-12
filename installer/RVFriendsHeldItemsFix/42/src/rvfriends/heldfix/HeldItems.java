package rvfriends.heldfix;

import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.WeakHashMap;

import zombie.characters.IsoGameCharacter;
import zombie.characters.animals.IsoAnimal;
import zombie.core.Core;
import zombie.core.ImmutableColor;
import zombie.core.skinnedmodel.ModelManager;
import zombie.core.skinnedmodel.advancedanimation.AnimatedModel;
import zombie.core.skinnedmodel.model.ModelInstance;
import zombie.core.skinnedmodel.model.ModelInstanceTextureInitializer;
import zombie.core.skinnedmodel.population.ClothingItem;
import zombie.core.skinnedmodel.visual.ItemVisual;
import zombie.entity.ComponentType;
import zombie.inventory.InventoryItem;
import zombie.inventory.types.HandWeapon;
import zombie.inventory.types.WeaponPart;
import zombie.scripting.ScriptManager;
import zombie.scripting.objects.ItemReplacement;
import zombie.scripting.objects.ModelScript;
import zombie.scripting.objects.ModelWeaponPart;
import zombie.ui.UI3DModel;

/**
 * Held items on the inventory 3D character, drawn as the game draws them on the player in the world.
 * Port of ModelManager.addEquippedModelInstance (42.22.2, lines 872-922 of the decompiled source) for the
 * UI's AnimatedModel. Everything fails open: on an unexpected error the hand is left to the game's own code
 * (the old look) and one line goes to the log.
 */
public final class HeldItems {
    static final String TAG = "[RVFriendsHeldItemsFix] ";
    private static final String PROP_R = "Bip01_Prop1", PROP_L = "Bip01_Prop2";

    private static final Set<Object> handsWanted = Collections.newSetFromMap(new WeakHashMap<>());
    private static final Set<Object> uiModels = Collections.newSetFromMap(new WeakHashMap<>());
    /** names taken off for the duration of DoCharacterModelEquipped, put back after it */
    private static final Map<Object, String[]> parked = new WeakHashMap<>();

    private static boolean ready, broken, loggedError;
    private static Field fPrimaryName, fSecondaryName, fUiAnimatedModel;
    private static Method mAddStatic2, mAddStatic4, mPostProcess, mAddClothingItem;

    private HeldItems() {}

    public static synchronized void wantsHands(Object animatedModel) {
        if (animatedModel != null) handsWanted.add(animatedModel);
    }

    public static synchronized void uiModel(Object ui3dModel) {
        try {
            if (!init()) return;
            Object am = fUiAnimatedModel.get(ui3dModel);
            if (am != null) uiModels.add(am);
        } catch (Throwable t) {
            error("could not read the UI model", t);
        }
    }

    private static boolean init() {
        if (ready) return true;
        if (broken) return false;
        try {
            Class<AnimatedModel> am = AnimatedModel.class;
            fPrimaryName = am.getDeclaredField("primaryHandModelName");
            fSecondaryName = am.getDeclaredField("secondaryHandModelName");
            mAddStatic2 = am.getDeclaredMethod("addStatic", String.class, String.class);
            mAddStatic4 = am.getDeclaredMethod("addStatic", String.class, String.class, String.class, String.class);
            mPostProcess = am.getDeclaredMethod("postProcessNewItemInstance", ModelInstance.class, ModelInstance.class, ImmutableColor.class);
            mAddClothingItem = am.getDeclaredMethod("addClothingItem", ItemVisual.class, ClothingItem.class);
            fUiAnimatedModel = UI3DModel.class.getDeclaredField("animatedModel");
            for (java.lang.reflect.AccessibleObject o : new java.lang.reflect.AccessibleObject[] {
                    fPrimaryName, fSecondaryName, mAddStatic2, mAddStatic4, mPostProcess, mAddClothingItem, fUiAnimatedModel }) {
                o.setAccessible(true);
            }
            ready = true;
            return true;
        } catch (Throwable t) {
            broken = true;
            System.out.println(TAG + "switched off: this game version's AnimatedModel/UI3DModel differ from 42.22.2 (" + t + ")");
            return false;
        }
    }

    /** Called on entry to AnimatedModel.DoCharacterModelEquipped. */
    public static synchronized void before(Object self) {
        if (!handsWanted.contains(self) || !uiModels.contains(self) || !init()) return;
        AnimatedModel model = (AnimatedModel) self;
        IsoGameCharacter chr = model.getCharacter();
        if (chr == null || chr instanceof IsoAnimal || model.getModelInstance() == null) return;
        try {
            InventoryItem primary = chr.getPrimaryHandItem();
            InventoryItem secondary = chr.getSecondaryHandItem();
            // as ModelManager.DoCharacterModelEquipped (lines 812-821)
            if (chr.isHideWeaponModel()) { primary = null; secondary = null; }
            if (chr.isHideEquippedHandL()) secondary = null;
            if (chr.isHideEquippedHandR()) primary = null;
            String[] names = { (String) fPrimaryName.get(self), (String) fSecondaryName.get(self) };
            boolean rightDone = hand(model, chr, primary, PROP_R, primary == null ? null : primary.getItemReplacementPrimaryHand());
            boolean leftDone = secondary == primary
                || hand(model, chr, secondary, PROP_L, secondary == null ? null : secondary.getItemReplacementSecondHand());
            // a hand drawn here (or empty) is taken off the method's own list; a hand that failed keeps the old look
            if (rightDone) fPrimaryName.set(self, null);
            if (leftDone) fSecondaryName.set(self, null);
            parked.put(self, names);
        } catch (Throwable t) {
            error("held items left as Viewpoint Interface draws them", t);
        }
    }

    /** Called on exit from AnimatedModel.DoCharacterModelEquipped: the caller's names are put back. */
    public static synchronized void after(Object self) {
        String[] names = parked.remove(self);
        if (names == null) return;
        try {
            fPrimaryName.set(self, names[0]);
            fSecondaryName.set(self, names[1]);
        } catch (Throwable t) {
            error("could not restore the hand model names", t);
        }
    }

    /** Draws one held item. Returns true when the hand is handled (drawn, or the game draws nothing for it). */
    private static boolean hand(AnimatedModel self, IsoGameCharacter chr, InventoryItem item, String bone, ItemReplacement replacement) {
        if (item == null) return true;
        try {
            ModelInstance root = self.getModelInstance();
            HandWeapon weapon = item instanceof HandWeapon ? (HandWeapon) item : null;
            if (item.getClothingItem() == null && weapon != null) {
                ModelInstance inst = addScaled(self, weapon.getStaticModel(), bone, null);
                if (inst == null) return true;   // the game draws nothing either (model not found)
                post(self, root, inst);
                // the gun itself is drawn now: a problem with its parts or blood texture must not draw it twice
                try {
                    addWeaponParts(self, weapon, inst);
                    if (!Core.getInstance().getOptionSimpleWeaponTextures()) texture(inst, item);
                } catch (Throwable t) {
                    error("could not add the parts or texture of " + safeType(item), t);
                }
                return true;
            }
            String staticModel = item.getStaticModel();
            if (replacement != null && !isEmpty(replacement.maskVariableValue)
                    && (replacement.clothingItem != null || !isBlank(staticModel))) {
                ItemVisual visual = item.getVisual();
                if (replacement.clothingItem != null && visual != null) {
                    // the held-bag model (Bag_Toolbox_LHand etc.), added the way the game adds a worn clothing model
                    if (!replacement.clothingItem.isReady()) return true;
                    int before = root.sub.size();
                    mAddClothingItem.invoke(self, visual, replacement.clothingItem);
                    if (root.sub.size() > before && requiresSmartTexture(item)) texture(root.sub.get(root.sub.size() - 1), item);
                    return true;
                }
                if (isBlank(staticModel)) return true;
                String forcedTex = null;
                if (visual != null && item.getClothingItem() != null) {
                    forcedTex = item.getClothingItem().getTextureChoices().get(visual.getTextureChoice());
                }
                ModelInstance inst;
                if (!isEmpty(replacement.attachment)) {
                    inst = ModelManager.instance.addStaticForcedTex(root, staticModel, replacement.attachment, replacement.attachment, forcedTex);
                    if (inst != null) root.sub.remove(inst);   // post() adds it back, owned by this model
                } else {
                    inst = addScaled(self, staticModel, bone, forcedTex);
                }
                if (inst == null) return true;
                post(self, root, inst);
                inst.maskVariableValue = replacement.maskVariableValue;
                if (visual != null) {
                    inst.tintR = visual.tint.r;
                    inst.tintG = visual.tint.g;
                    inst.tintB = visual.tint.b;
                }
                if (requiresSmartTexture(item)) texture(inst, item);
                return true;
            }
            // Any other item: the game shows it in the hand while an action uses it (eating, reading...), with its
            // model script's size, as below. ModelManager.addEquippedModelInstance lines 903-919.
            if (isBlank(staticModel)) return true;
            if (item.hasComponent(ComponentType.FluidContainer) && item.getFluidContainer().getFilledRatio() > 0.5F) {
                ModelScript fluid = ScriptManager.instance.getModelScript(item.getWorldStaticItem() + "_Fluid");
                if (fluid != null) staticModel = item.getWorldStaticItem() + "_Fluid";
            }
            ModelInstance inst = addScaled(self, staticModel, bone, null);
            if (inst == null) return true;
            post(self, root, inst);
            if (requiresSmartTexture(item)) texture(inst, item);
            return true;
        } catch (Throwable t) {
            error("could not draw " + safeType(item) + " in the inventory character; it keeps the old look", t);
            return false;
        }
    }

    /** AnimatedModel.addStatic plus the model script's scale and attachments, as ModelManager.addStaticForcedTex does. */
    private static ModelInstance addScaled(AnimatedModel self, String staticModel, String bone, String forcedTex) throws Exception {
        if (isBlank(staticModel)) return null;
        ModelInstance inst;
        ModelScript script = ScriptManager.instance.getModelScript(staticModel);
        if (forcedTex == null) {
            inst = (ModelInstance) mAddStatic2.invoke(self, staticModel, bone);
        } else {
            String mesh = staticModel, shader = null;
            if (script != null) { mesh = script.getMeshName(); shader = script.getShaderName(); }
            inst = (ModelInstance) mAddStatic4.invoke(self, mesh, forcedTex, bone, shader);
        }
        if (inst != null && script != null) inst.applyModelScriptScale(staticModel);
        return inst;
    }

    /** Scopes, lights, slings... as ModelManager.addWeaponPartModels (lines 960-975). */
    private static void addWeaponParts(AnimatedModel self, HandWeapon weapon, ModelInstance parent) throws Exception {
        ArrayList<ModelWeaponPart> modelParts = weapon.getModelWeaponPart();
        if (modelParts == null) return;
        List<WeaponPart> parts = weapon.getAllWeaponParts();
        for (int i = 0; i < parts.size(); i++) {
            WeaponPart part = parts.get(i);
            for (int j = 0; j < modelParts.size(); j++) {
                ModelWeaponPart mwp = modelParts.get(j);
                if (part.getFullType().equals(mwp.partType)) {
                    ModelInstance sub = ModelManager.instance.addStatic(parent, mwp.modelName, mwp.attachmentNameSelf, mwp.attachmentParent);
                    if (sub != null) {
                        parent.sub.remove(sub);   // as AnimatedModel does for a belt item's children
                        post(self, parent, sub);
                    }
                }
            }
        }
    }

    private static void post(AnimatedModel self, ModelInstance parent, ModelInstance inst) throws Exception {
        mPostProcess.invoke(self, parent, inst, ImmutableColor.white);
    }

    /** Blood, tint and fluid colour on the item's texture, as the game does. Never fails the hand: the model is drawn already. */
    private static void texture(ModelInstance inst, InventoryItem item) {
        try {
            ModelInstanceTextureInitializer init = ModelInstanceTextureInitializer.alloc();
            init.init(inst, item);
            inst.setTextureInitializer(init);
        } catch (Throwable t) {
            error("could not colour " + safeType(item), t);
        }
    }

    /** ModelManager.requiresSmartTexture (lines 1886-1894). */
    private static boolean requiresSmartTexture(InventoryItem item) {
        if (item.getColorRed() != 1.0F || item.getColorGreen() != 1.0F || item.getColorBlue() != 1.0F) return true;
        return item.hasComponent(ComponentType.FluidContainer) && !item.getFluidContainer().isEmpty();
    }

    private static boolean isEmpty(String s) { return s == null || s.isEmpty(); }
    private static boolean isBlank(String s) { return s == null || s.trim().isEmpty(); }

    private static String safeType(InventoryItem item) {
        try { return item.getFullType(); } catch (Throwable t) { return "an item"; }
    }

    private static void error(String what, Throwable t) {
        if (loggedError) return;
        loggedError = true;
        System.out.println(TAG + what + ": " + t);
        t.printStackTrace(System.out);
    }
}
