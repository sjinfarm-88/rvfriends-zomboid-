package rvfriends.aim;

import java.util.HashSet;
import java.util.List;
import java.util.Set;

import zombie.inventory.types.HandWeapon;
import zombie.inventory.types.WeaponPart;
import zombie.scripting.ScriptManager;
import zombie.scripting.objects.ModelScript;
import zombie.scripting.objects.ModelWeaponPart;

/** What is mounted where a scope goes, and whether this can aim through it. Runs on the game's thread. */
final class Optic {
    private static final Set<String> told = new HashSet<>();
    private static String last;
    private static boolean lastUsable;

    static boolean on(HandWeapon weapon) {
        return weapon.getWeaponPart("Scope") != null;
    }

    /** True without one: the gun's own sights are free then. */
    static boolean usable(HandWeapon weapon) {
        WeaponPart sight = weapon.getWeaponPart("Scope");
        if (sight == null) return true;
        String both = sight.getFullType() + " on " + weapon.getFullType();
        if (!both.equals(last)) {
            last = both;
            String problem = problem(weapon, sight.getFullType());
            lastUsable = problem == null;
            if (problem != null && told.add(both)) Aim.say(both + " keeps Viewpoint's own aim: " + problem);
        }
        return lastUsable;
    }

    private static String problem(HandWeapon weapon, String type) {
        List<ModelWeaponPart> models = weapon.getModelWeaponPart();
        if (models == null) return "the sight has no model on this gun";
        for (ModelWeaponPart part : models) {
            ModelScript model = type.equals(part.partType) ? ScriptManager.instance.getModelScript(part.modelName) : null;
            if (model == null || model.getAttachmentById(GunModel.REAR) == null || model.getAttachmentById(GunModel.FRONT) == null) continue;
            if (model.getAttachmentById(GunModel.RIM) == null) continue;
            return model.getAttachmentById(GunModel.DOT) == null ? "aiming through a scope is not built yet" : null;
        }
        return "the sight's model has no marks";
    }

    private Optic() {}
}
