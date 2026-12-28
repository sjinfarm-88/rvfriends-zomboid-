package rvflimbs;

import java.io.BufferedInputStream;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.lang.reflect.Field;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.TreeMap;
import zombie.ZomboidFileSystem;
import zombie.core.skinnedmodel.ModelManager;
import zombie.core.skinnedmodel.model.CharacterMask;
import zombie.core.skinnedmodel.population.ClothingItem;
import zombie.core.skinnedmodel.visual.HumanVisual;
import zombie.core.skinnedmodel.visual.ItemVisual;
import zombie.core.skinnedmodel.visual.ItemVisuals;
import zombie.core.textures.Texture;

public final class SkinCuts {
    private static final String DRAWN = "media/textures/Clothes/RVFLimbs/Masks/Half_", OWN = "RVFLimbs/skin-ends/";
    private static final String[] CODES = {"LA", "RA", "LL", "RL"};
    private static final CharacterMask.Part[] PARTS = {CharacterMask.Part.LeftArm, CharacterMask.Part.RightArm, CharacterMask.Part.LeftLeg, CharacterMask.Part.RightLeg, CharacterMask.Part.Crotch};
    private static final int CROTCH = 4;

    private record Cut(SkinEnd.Bone bone, char side, double mm) {
        int slot() {
            return (bone.arm() ? 0 : 2) + (side == 'L' ? 0 : 1);
        }

        boolean reaches(int part) {
            return part == slot() || part == CROTCH && bone == SkinEnd.Bone.THIGH;
        }
    }

    private static final Map<String, Texture> made = new HashMap<>();
    private static Map<String, Cut> cuts;
    private static Map<String, Texture> shared;
    private static boolean off;

    private SkinCuts() {
    }

    public static void dressed(Object creator, HumanVisual look, ItemVisuals worn) {
        if (off) return;
        try {
            Object body = field(creator, "chrData").get(creator);
            replace(body, look.isFemale(), worn);
            for (Object item : (List<?>) field(creator, "itemData").get(creator)) replace(item, look.isFemale(), worn);
        } catch (ReflectiveOperationException | IOException | RuntimeException | LinkageError e) {
            off = true;
            System.out.println("[RVFLimbs] the drawn masks stay in use: " + e);
        }
    }

    private static void replace(Object painted, boolean woman, ItemVisuals worn) throws ReflectiveOperationException, IOException {
        Field folder = field(painted, "maskFolder");
        String drawn = (String) folder.get(painted);
        if (drawn != null && drawn.startsWith(DRAWN)) folder.set(painted, own(drawn, woman, worn));
    }

    private static synchronized String own(String drawn, boolean woman, ItemVisuals worn) throws ReflectiveOperationException, IOException {
        SkinnedShape skin = OtherBodies.skin(woman);
        if (skin == null) return drawn;
        Map<Integer, Cut> wanted = new TreeMap<>();
        for (String code : drawn.substring(DRAWN.length()).split("_")) {
            for (int slot = 0; slot < CODES.length; slot++) {
                if (!code.startsWith(CODES[slot])) continue;
                Cut cut = wornIn(slot, code.endsWith("H"), woman, worn);
                if (cut != null) wanted.put(slot, cut);
            }
        }
        if (wanted.isEmpty()) return drawn;
        StringBuilder name = new StringBuilder(OWN + Integer.toHexString(OtherBodies.fileOf(woman).hashCode()) + "/" + drawn.substring(DRAWN.length()));
        for (Cut cut : wanted.values()) name.append('/').append(cut.bone).append(cut.side).append(cut.mm);
        String folder = name.toString();
        int flags = ModelManager.instance.getTextureFlags();
        for (CharacterMask.Part part : CharacterMask.Part.leaves()) {
            String file = "/" + part + ".png";
            if (shared().containsKey(folder + file)) continue;
            int number = Arrays.asList(PARTS).indexOf(part);
            List<Cut> reaching = wanted.values().stream().filter(cut -> cut.reaches(number)).toList();
            Texture picture = reaching.isEmpty() ? Texture.getSharedTexture(drawn + file, flags) : picture(skin, OtherBodies.fileOf(woman), number, reaching);
            if (picture == null) return drawn;
            shared().put(folder + file, picture);
        }
        return folder;
    }

    private static Texture picture(SkinnedShape skin, String body, int part, List<Cut> reaching) throws IOException {
        String key = body + " " + part + " " + reaching;
        Texture ready = made.get(key);
        if (ready != null) return ready;
        byte[] stays = null;
        for (Cut cut : reaching) {
            byte[] one = SkinEnd.stays(skin, cut.side, cut.bone, cut.mm, OtherBodies.partOfDot(), part + 1);
            if (one == null) return null;
            for (int i = 0; stays != null && i < one.length; i++) one[i] &= stays[i];
            stays = one;
        }
        try {
            ready = new Texture("RVFLimbs skin end " + made.size(), new BufferedInputStream(new ByteArrayInputStream(SkinEnd.png(stays))), false);
        } catch (Exception e) {
            throw new IOException(e);
        }
        made.put(key, ready);
        return ready;
    }

    private static Cut wornIn(int slot, boolean high, boolean woman, ItemVisuals worn) throws IOException {
        for (int i = 0; i < worn.size(); i++) {
            ItemVisual visual = worn.get(i);
            ClothingItem item = visual == null ? null : visual.getClothingItem();
            String model = item == null ? null : item.getModel(woman);
            if (model == null) continue;
            String mesh = model.replace('\\', '/').toLowerCase(Locale.ROOT);
            Cut cut = cuts().get(mesh.substring(mesh.lastIndexOf('/') + 1).split("[~.|]")[0]);
            if (cut != null && cut.slot() == slot && high == (cut.bone == SkinEnd.Bone.UPPER_ARM || cut.bone == SkinEnd.Bone.THIGH)) return cut;
        }
        return null;
    }

    private static Map<String, Cut> cuts() throws IOException {
        if (cuts != null) return cuts;
        Map<String, Cut> read = new HashMap<>();
        for (String line : Files.readAllLines(Path.of(ZomboidFileSystem.instance.getString("media/RVFLimbs/skin-ends.txt")))) {
            String[] word = line.trim().split("\\s+");
            if (word.length < 3 || word[0].startsWith("#") || !(word[0].contains("Arm") || word[0].contains("Leg"))) continue;
            SkinEnd.Bone bone = SkinEnd.Bone.of(word[1]);
            if (bone != null) read.put(word[0].toLowerCase(Locale.ROOT), new Cut(bone, word[1].charAt("Bip01_".length()), Double.parseDouble(word[2])));
        }
        return cuts = read;
    }

    @SuppressWarnings("unchecked")
    private static Map<String, Texture> shared() throws ReflectiveOperationException {
        if (shared == null) {
            Field table = Texture.class.getDeclaredField("s_sharedTextureTable");
            table.setAccessible(true);
            shared = (Map<String, Texture>) table.get(null);
        }
        return shared;
    }

    private static Field field(Object of, String name) throws NoSuchFieldException {
        Field field = of.getClass().getDeclaredField(name);
        field.setAccessible(true);
        return field;
    }
}
