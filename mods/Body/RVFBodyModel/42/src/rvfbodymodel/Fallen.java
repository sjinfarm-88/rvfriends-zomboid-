package rvfbodymodel;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.WeakHashMap;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import zombie.core.skinnedmodel.advancedanimation.AnimatedModel;
import zombie.core.skinnedmodel.model.Model;
import zombie.core.skinnedmodel.visual.BaseVisual;
import zombie.core.skinnedmodel.visual.HumanVisual;
import zombie.core.skinnedmodel.visual.ItemVisual;
import zombie.iso.objects.IsoDeadBody;

/** A dead player keeps the body and height from life. The game saves neither, so the looks carry a marker that names both, and an elven skin tone. */
public final class Fallen {
    private static final String MARKER = "RVFBodyModel.Body";
    private static final Pattern BODY_PERCENT_TONE = Pattern.compile("(\\w{1,40})/(\\d{2,3})(?:/(\\w{1,40}))?");
    private static final long OBJECTS = 2L;
    private static final Map<HumanVisual, Float> heights = Collections.synchronizedMap(new WeakHashMap<>());
    private static final Set<IsoDeadBody> drawnTooEarly = Collections.synchronizedSet(Collections.newSetFromMap(new WeakHashMap<>()));

    private Fallen() {
    }

    /** The game and Viewpoint both ask a dead body for its looks right before they draw it anew. */
    public static void dress(IsoDeadBody dead, BaseVisual looks) {
        if (!(looks instanceof HumanVisual visual) || dead.isZombie() || dead.isSkeleton()) return;
        Matcher mark = markOn(visual);
        if (mark == null) return;
        String body = mark.group(1);
        Model model = Bodies.modelFor(body, dead.getWornItems(), dead.isFemale(), visual);
        if (model != null) {
            visual.setForceModel(model);
            heights.put(visual, Integer.parseInt(mark.group(2)) / 100f);
        }
        if (model == null ? Bodies.isKnown(body) : !Bodies.complete(model, dead.getWornItems(), visual)) drawnTooEarly.add(dead);
    }

    private static Matcher markOn(HumanVisual visual) {
        List<ItemVisual> shown = visual.getBodyVisuals();
        for (int i = 0; i < shown.size(); i++) {
            if (!MARKER.equals(shown.get(i).getItemType())) continue;
            String text = shown.get(i).getAlternateModelName();
            Matcher mark = text == null ? null : BODY_PERCENT_TONE.matcher(text);
            return mark != null && mark.matches() ? mark : null;
        }
        return null;
    }

    static String toneOf(HumanVisual visual) {
        Matcher mark = markOn(visual);
        return mark == null ? null : mark.group(3);
    }

    public static void redraw() {
        if (drawnTooEarly.isEmpty()) return;
        List<IsoDeadBody> due = new ArrayList<>();
        synchronized (drawnTooEarly) {
            drawnTooEarly.removeIf(dead -> ready(dead) && due.add(dead));
        }
        for (IsoDeadBody dead : due) {
            dead.invalidateCorpse();
            dead.invalidateRenderChunkLevel(OBJECTS);
        }
    }

    private static boolean ready(IsoDeadBody dead) {
        HumanVisual visual = dead.getHumanVisual();
        Matcher mark = visual == null ? null : markOn(visual);
        if (mark == null) return true;
        Model model = Bodies.modelFor(mark.group(1), dead.getWornItems(), dead.isFemale(), visual);
        return model != null && Bodies.complete(model, dead.getWornItems(), visual);
    }

    public static void stretch(AnimatedModel model, BaseVisual looks) {
        Heights.lay(model, looks instanceof HumanVisual visual && Bodies.bodyOf(visual.getModel()) != null ? heights.get(visual) : null);
    }

    /** The game keeps one picture for all dead that look alike to it, and it knows nothing of our bodies and heads. */
    public static String pictureName(String name, BaseVisual looks) {
        if (!(looks instanceof HumanVisual visual)) return name;
        Model model = visual.getModel();
        if (Bodies.bodyOf(model) == null) return name;
        StringBuilder ours = new StringBuilder(name).append('|').append(System.identityHashCode(model)).append('|').append(heights.get(visual));
        for (ItemVisual shown : visual.getBodyVisuals()) ours.append('|').append(shown.getItemType()).append(shown.getTextureChoice());
        return ours.toString();
    }
}
