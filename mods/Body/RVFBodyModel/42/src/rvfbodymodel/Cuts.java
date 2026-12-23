package rvfbodymodel;

import java.io.File;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.TreeMap;
import zombie.ZomboidFileSystem;
import zombie.characters.WornItems.WornItems;
import zombie.core.skinnedmodel.model.CharacterMask;
import zombie.core.skinnedmodel.population.ClothingItem;
import zombie.core.skinnedmodel.visual.HumanVisual;
import zombie.core.skinnedmodel.visual.ItemVisual;
import zombie.gameStates.ChooseGameInfo;

/** Our body ends where something worn takes the place of an arm or a leg. Each mod names its pieces in media/RVFBodyModel/cuts.txt: mesh, bone, millimetres below that bone's joint. */
public final class Cuts {
    static final String NONE = "";
    static final String TAG = "~cut";
    private static final String FILE = "media/RVFBodyModel/cuts.txt";
    private static final float TENTH = 0.1f / 1840;

    private static List<String> readFor;
    private static Map<String, Map<String, Integer>> byMesh = Map.of();

    private static final ThreadLocal<Boolean> ourBody = ThreadLocal.withInitial(() -> false);

    private Cuts() {
    }

    /** looks: whose skin the game starts to paint, or null when it is done. */
    public static void dressing(Object looks) {
        ourBody.set(looks instanceof HumanVisual visual && Bodies.bodyOf(visual.getModel()) != null);
    }

    /** The game can only hide a whole arm or leg. Our body ends at the cut instead, so it keeps its skin above it. */
    public static CharacterMask maskFor(ItemVisual item, CharacterMask mask) {
        return ourBody.get() && replacesLimb(item.getClothingItem()) ? new CharacterMask() : mask;
    }

    private static boolean replacesLimb(ClothingItem item) {
        Map<String, Integer> cuts = new HashMap<>();
        for (boolean female : new boolean[] {false, true}) add(known(), item, female, cuts);
        return !cuts.isEmpty();
    }

    static String of(WornItems worn, HumanVisual visual, boolean female) {
        Map<String, Map<String, Integer>> known = known();
        if (known.isEmpty()) return NONE;
        Map<String, Integer> cuts = new TreeMap<>();
        for (int i = 0; worn != null && i < worn.size(); i++) add(known, worn.getItemByIndex(i).getClothingItem(), female, cuts);
        List<ItemVisual> shown = visual == null ? List.of() : visual.getBodyVisuals();
        for (int i = 0; i < shown.size(); i++) add(known, shown.get(i).getClothingItem(), female, cuts);
        return text(cuts);
    }

    private static void add(Map<String, Map<String, Integer>> known, ClothingItem item, boolean female, Map<String, Integer> to) {
        if (item == null) return;
        for (String mesh : new String[] {item.getModel(female), item.getAltModel(female)}) {
            Map<String, Integer> cuts = mesh == null || mesh.isBlank() ? null : known.get(SwingKind.name(mesh));
            if (cuts != null) cuts.forEach((bone, at) -> to.merge(bone, at, Math::min));
        }
    }

    /** What stands in the name of a mesh that is cut, bones in order, so that the same cuts always have the same name. */
    static String text(Map<String, Integer> cuts) {
        if (cuts.isEmpty()) return NONE;
        StringBuilder out = new StringBuilder(TAG);
        new TreeMap<>(cuts).forEach((bone, at) -> out.append('+').append(bone).append('=').append(at));
        return out.toString();
    }

    private static synchronized Map<String, Map<String, Integer>> known() {
        List<String> mods = ZomboidFileSystem.instance.getModIDs();
        if (mods.equals(readFor)) return byMesh;
        Map<String, Map<String, Integer>> found = new HashMap<>();
        for (String id : mods) {
            ChooseGameInfo.Mod mod = ChooseGameInfo.getAvailableModDetails(id);
            if (mod == null) continue;
            for (String folder : new String[] {mod.getCommonDir(), mod.getVersionDir()}) if (folder != null) read(new File(folder, FILE), found);
        }
        byMesh = found;
        readFor = new ArrayList<>(mods);
        return found;
    }

    static void read(File file, Map<String, Map<String, Integer>> into) {
        if (!file.isFile()) return;
        try {
            for (String line : Files.readAllLines(file.toPath(), StandardCharsets.UTF_8)) {
                String[] w = line.trim().split("\\s+");
                if (w.length < 3 || w[0].startsWith("#")) continue;
                into.computeIfAbsent(SwingKind.name(w[0]), mesh -> new HashMap<>()).put(w[1].toLowerCase(Locale.ROOT), Math.round(Float.parseFloat(w[2]) * 10));
            }
        } catch (IOException | RuntimeException e) {
            System.out.println("[RVFBodyModel] cannot read " + file + ": " + e);
        }
    }

    /** Collapses the triangles past each cut and draws the last ring onto the cut, so the edge is straight. The skirt sheets, keep, stay whole. */
    static int leaveOut(String text, float[] raw, boolean[] keep, float[] weights, int[] bones, String[] names, int[] parents, float[][] offsets, int[] elements) {
        int gone = 0;
        for (String cut : text.substring(TAG.length() + 1).split("\\+")) {
            int eq = cut.indexOf('='), bone = -1;
            for (int b = 0; b < names.length; b++) if (cut.substring(0, eq).equalsIgnoreCase(names[b])) bone = b;
            if (bone < 0 || offsets[bone] == null) throw new IllegalStateException("no bone " + cut.substring(0, eq) + " in the body");
            gone += leaveOut(bone, Integer.parseInt(cut.substring(eq + 1)) * TENTH, raw, keep, weights, bones, parents, offsets[bone], elements);
        }
        return gone;
    }

    private static int leaveOut(int bone, float at, float[] raw, boolean[] keep, float[] weights, int[] bones, int[] parents, float[] toBone, int[] elements) {
        float[] past = new float[raw.length / 3];
        for (int v = 0; v < past.length; v++) {
            boolean limb = false;
            for (int k = v * 4; k < v * 4 + 4 && !keep[v]; k++) limb |= weights[k] > 0 && below(bones[k], bone, parents);
            if (limb) past[v] = toBone[0] * raw[v * 3] + toBone[1] * raw[v * 3 + 1] + toBone[2] * raw[v * 3 + 2] + toBone[3] - at;
        }
        boolean[] edge = new boolean[past.length];
        int gone = 0;
        for (int t = 0; t + 2 < elements.length; t += 3) {
            int a = elements[t], b = elements[t + 1], c = elements[t + 2];
            if (past[a] > 0 && past[b] > 0 && past[c] > 0) {
                elements[t + 1] = elements[t + 2] = a;
                gone++;
            } else {
                for (int j = t; j < t + 3; j++) edge[elements[j]] |= past[elements[j]] > 0;
            }
        }
        for (int v = 0; v < past.length; v++) if (edge[v]) for (int k = 0; k < 3; k++) raw[v * 3 + k] -= past[v] * toBone[k];
        return gone;
    }

    private static boolean below(int bone, int top, int[] parents) {
        for (int b = bone, steps = 0; b >= 0 && b < parents.length && steps < parents.length; b = parents[b], steps++) if (b == top) return true;
        return false;
    }
}
