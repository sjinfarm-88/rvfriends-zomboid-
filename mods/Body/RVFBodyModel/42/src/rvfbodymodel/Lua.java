package rvfbodymodel;

import se.krka.kahlua.integration.annotations.LuaMethod;
import zombie.characters.IsoGameCharacter;
import zombie.core.skinnedmodel.model.Model;

public final class Lua {
    private Lua() {
    }

    @LuaMethod(name = "RVFBodyModel_choose", global = true)
    public static boolean choose(String username, String body) {
        return Bodies.choose(username, body);
    }

    @LuaMethod(name = "RVFBodyModel_isKnown", global = true)
    public static boolean isKnown(String body) {
        return Bodies.isKnown(body);
    }

    @LuaMethod(name = "RVFBodyModel_takesHeads", global = true)
    public static boolean takesHeads(String body) {
        return Bodies.takesHeads(body);
    }

    /** Whether lines, freckles and make-up are painted from pictures made for this head, such as F_Ruth. */
    @LuaMethod(name = "RVFBodyModel_paintsDetails", global = true)
    public static boolean paintsDetails(String head) {
        return Stains.hasDetails(head);
    }

    @LuaMethod(name = "RVFBodyModel_model", global = true)
    public static Model model(String body) {
        return Bodies.readyModel(body);
    }

    @LuaMethod(name = "RVFBodyModel_modelFor", global = true)
    public static Model modelFor(IsoGameCharacter chr, String body) {
        return Bodies.modelFor(chr, body);
    }

    @LuaMethod(name = "RVFBodyModel_shown", global = true)
    public static String shown(String username) {
        return Bodies.shownFor(username);
    }

    @LuaMethod(name = "RVFBodyModel_redrawFallen", global = true)
    public static void redrawFallen() {
        Fallen.redraw();
    }

    @LuaMethod(name = "RVFBodyModel_setHeight", global = true)
    public static float setHeight(String username, float height) {
        return Heights.set(username, height);
    }

    @LuaMethod(name = "RVFBodyModel_height", global = true)
    public static float height(String username) {
        return Heights.get(username);
    }

    @LuaMethod(name = "RVFBodyModel_swing", global = true)
    public static String swing(String liveliness) {
        return Swinging.choose(liveliness);
    }

    @LuaMethod(name = "RVFBodyModel_previewHeight", global = true)
    public static void previewHeight(zombie.core.skinnedmodel.animation.AnimationPlayer skeleton, float height) {
        Heights.preview(skeleton, height);
    }

    @LuaMethod(name = "RVFBodyModel_previewHeightUI", global = true)
    public static void previewHeightUI(Object ui, float height) {
        Heights.previewUI(ui, height);
    }
}
