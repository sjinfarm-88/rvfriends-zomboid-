package rvfbodymodel;

import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import zombie.characters.IsoGameCharacter;
import zombie.characters.IsoPlayer;
import zombie.core.skinnedmodel.ModelManager;
import zombie.core.skinnedmodel.model.Model;

public final class Bodies {
    private static final String SCRIPT_PREFIX = "RVFBodyModel_";
    private static final Map<String, String> chosenByPlayer = new ConcurrentHashMap<>();
    private static final Map<String, String> shownByPlayer = new ConcurrentHashMap<>();
    private static final Map<String, Model> loaded = new ConcurrentHashMap<>();
    private static final Map<Model, Map<String, Float>> girthByModel = new ConcurrentHashMap<>();
    private static final Map<Model, String> bodyByModel = new ConcurrentHashMap<>();

    private Bodies() {
    }

    public static Model bodyFor(IsoGameCharacter chr, Model vanilla) {
        if (!(chr instanceof IsoPlayer player) || player.isAnimal()) return vanilla;
        String body = chosenByPlayer.get(nameOf(player));
        Model model = body == null ? null : loaded.get(body);
        return model != null && model.isReady() ? model : vanilla;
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
        if (zombie.scripting.ScriptManager.instance.getModelScript(SCRIPT_PREFIX + body) == null) return null;
        model = ModelManager.instance.getLoadedModel(SCRIPT_PREFIX + body);
        if (model != null) {
            loaded.put(body, model);
            bodyByModel.put(model, body);
            Map<String, Float> girth = Girth.forBody(body);
            if (girth != null) girthByModel.put(model, girth);
        }
        return model;
    }

    public static String bodyOf(Model model) {
        return model == null ? null : bodyByModel.get(model);
    }

    public static Map<String, Float> girthOf(Model model) {
        return girthByModel.get(model);
    }

    private static String nameOf(IsoPlayer player) {
        String name = player.getUsername();
        return name == null ? "" : name;
    }
}
