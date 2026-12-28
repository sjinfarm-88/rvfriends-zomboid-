package rvflimbs;

import zombie.core.skinnedmodel.model.CharacterMask;
import zombie.core.skinnedmodel.model.ModelInstance;
import zombie.core.skinnedmodel.population.ClothingItem;
import zombie.core.skinnedmodel.visual.ItemVisual;

/** What a garment with a model of its own is cut by: other clothes over it, and our hidden outer pieces only where it covers the lost hand or foot itself. */
public final class Overlay {
    private static final String[] HIDDEN = {"RVFLimbs.Worn_NoHand_", "RVFLimbs.Worn_NoFoot_", "RVFLimbs.Worn_Over_"};
    private static final ThreadLocal<Overlay> soFar = ThreadLocal.withInitial(Overlay::new);

    public final CharacterMask mask = new CharacterMask();
    public String folder;
    private boolean oursIsOver;

    private Overlay() {
    }

    /** Called for every worn piece, from the outermost inwards; null leaves the game's own answer. */
    public static Overlay next(ModelInstance model, ItemVisual piece, ClothingItem clothing, CharacterMask gameMask, String gameFolder) {
        if (piece == null || clothing == null) return null;
        Overlay others = soFar.get();
        if (gameMask.isAllVisible()) others.startOver(gameFolder);
        if (isHidden(piece)) {
            others.oursIsOver = true;
            return null;
        }
        Overlay cut = others.oursIsOver && model != null && !Pairs.isPair(piece) ? others.over(clothing, gameMask) : null;
        clothing.getCombinedMask(others.mask);
        if (!ClothingItem.s_masksFolderDefault.equalsIgnoreCase(clothing.underlayMasksFolder)) others.folder = clothing.underlayMasksFolder;
        return cut;
    }

    private void startOver(String gameFolder) {
        mask.setAllVisible(true);
        folder = gameFolder;
        oursIsOver = false;
    }

    private Overlay over(ClothingItem clothing, CharacterMask gameMask) {
        Overlay cut = new Overlay();
        cut.mask.copyFrom(mask);
        cut.folder = folder;
        CharacterMask uncovered = new CharacterMask();
        clothing.getCombinedMask(uncovered);
        for (CharacterMask.Part part : CharacterMask.Part.leaves())
            if (!uncovered.isPartVisible(part) && !gameMask.isPartVisible(part)) cut.mask.setPartVisible(part, false);
        return cut;
    }

    private static boolean isHidden(ItemVisual piece) {
        String type = piece.getItemType();
        if (type != null) for (String ours : HIDDEN) if (type.startsWith(ours)) return true;
        return false;
    }
}
