package rvfbodymodel;

import zombie.core.skinnedmodel.model.Model;
import se.krka.kahlua.integration.annotations.LuaMethod;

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

    @LuaMethod(name = "RVFBodyModel_model", global = true)
    public static Model model(String body) {
        return Bodies.readyModel(body);
    }

    @LuaMethod(name = "RVFBodyModel_shown", global = true)
    public static String shown(String username) {
        return Bodies.shownFor(username);
    }

    @LuaMethod(name = "RVFBodyModel_setHeight", global = true)
    public static float setHeight(String username, float height) {
        return Heights.set(username, height);
    }

    @LuaMethod(name = "RVFBodyModel_height", global = true)
    public static float height(String username) {
        return Heights.get(username);
    }

    @LuaMethod(name = "RVFBodyModel_previewHeight", global = true)
    public static void previewHeight(zombie.core.skinnedmodel.animation.AnimationPlayer skeleton, float height) {
        Heights.preview(skeleton, height);
    }
}
