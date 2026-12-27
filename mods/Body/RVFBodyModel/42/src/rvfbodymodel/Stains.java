package rvfbodymodel;

import java.io.File;
import java.io.IOException;
import java.lang.reflect.Field;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.WeakHashMap;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.lwjgl.opengl.GL11;
import rvfbodymodel.StainPainter.Edge;
import rvfbodymodel.StainPainter.Reach;
import zombie.ZomboidFileSystem;
import zombie.characterTextures.CharacterSmartTexture;
import zombie.characterTextures.ItemSmartTexture;
import zombie.core.ImmutableColor;
import zombie.core.skinnedmodel.ModelManager;
import zombie.core.skinnedmodel.model.ModelInstance;
import zombie.core.skinnedmodel.model.ModelInstanceTextureCreator;
import zombie.core.skinnedmodel.model.ModelMesh;
import zombie.core.textures.Texture;

/** Blood and dirt on our own skins, everything the game paints on a face on our separate heads, and smaller copies of both. Render thread only. */
public final class Stains {
    private static final String PICTURES = "media/textures/";
    private static final String BLOOD = PICTURES + "BloodTextures/";
    /** Our heads have their own eyes and brows, so the creator's drawn ones stay off them. */
    private static final Pattern OTHER_FACE = Pattern.compile("RVFFaces[/\\\\][FM][/\\\\]");
    /** Lines, freckles, make-up: the creator has them once in the game's layout and once more in the layout that all our heads share. */
    private static final Pattern DETAIL = Pattern.compile("(.*RVFFaces[/\\\\])Detail([/\\\\][^/\\\\]+\\.png)");
    private static final Pattern OURS = Pattern.compile("media[/\\\\]textures[/\\\\]Body[/\\\\]RVF(?:Head)?_(.+)_" + Tones.TONE + "\\.png");
    private static final Map<String, File> meshes = new HashMap<>();
    private static final Map<String, File> detailMaps = new HashMap<>();
    private static final Map<String, String> redrawn = new HashMap<>();
    private static final Map<String, Reach> reaching = new HashMap<>();
    private static final Map<String, Boolean> skirts = new HashMap<>();
    private static final Map<ModelInstanceTextureCreator, Long> waiting = new WeakHashMap<>();
    private static final long PATIENCE = 3_000_000_000L;
    private static final long FORGOTTEN = 10_000_000_000L;
    private static final float[] noBlood = new float[0];
    private static boolean broken;
    private static Fields fields;
    private static float[] heldBlood = noBlood;
    private static float[] heldDirt = noBlood;

    /** The game keeps what it is about to paint in private fields. */
    private record Fields(Field character, Field allItems, Field items, Field body, Field blood, Field dirt, Field skin, Field instance, Field picture, Field tint, Field hue) {
        static Fields find(Object creator) throws ReflectiveOperationException {
            Field character = open(creator.getClass(), "chrData"), all = open(creator.getClass(), "itemData"), items = open(creator.getClass(), "localItemData");
            Class<?> body = character.getType(), item = Class.forName(creator.getClass().getName() + "$ItemData", false, creator.getClass().getClassLoader());
            return new Fields(character, all, items, open(body, "modelInstance"), open(body, "blood"), open(body, "dirt"), open(body, "baseTexture"),
                open(item, "modelInstance"), open(item, "baseTexture"), open(item, "tint"), open(item, "hue"));
        }

        private static Field open(Class<?> type, String name) throws ReflectiveOperationException {
            for (Class<?> c = type; c != null; c = c.getSuperclass()) {
                for (Field field : c.getDeclaredFields()) {
                    if (!field.getName().equals(name)) continue;
                    field.setAccessible(true);
                    return field;
                }
            }
            throw new NoSuchFieldException(type.getName() + '.' + name);
        }
    }

    private Stains() {
    }

    /** Takes the blood and dirt away from the game when the skin is ours, so that it is painted once. */
    public static void beforeSkin(ModelInstanceTextureCreator creator) {
        heldBlood = heldDirt = noBlood;
        if (broken) return;
        try {
            Fields f = fields(creator);
            giveBack(f, (List<?>) f.allItems.get(creator));
            Object character = f.character.get(creator);
            String skin = (String) f.skin.get(character);
            float[] blood = (float[]) f.blood.get(character), dirt = (float[]) f.dirt.get(character);
            if (!any(blood) && !any(dirt) || meshFor(skin) == null || !StainPainter.ready()) return;
            heldBlood = blood.clone();
            heldDirt = dirt.clone();
            Arrays.fill(blood, 0);
            Arrays.fill(dirt, 0);
        } catch (ReflectiveOperationException | RuntimeException e) {
            giveUp(e);
        }
    }

    /** The game puts the clean picture back on a head without freeing the painted one. */
    private static void giveBack(Fields f, List<?> items) throws ReflectiveOperationException {
        for (int i = 0; i < items.size(); i++) {
            Object item = items.get(i);
            if (!(f.instance.get(item) instanceof ModelInstance instance) || !(instance.tex instanceof ItemSmartTexture painted)) continue;
            if (!((String) f.picture.get(item)).contains("RVFHead_")) continue;
            painted.destroy();
            instance.tex = null;
        }
    }

    public static void afterSkin(ModelInstanceTextureCreator creator, CharacterSmartTexture skin) {
        if (heldBlood.length == 0) return;
        float[] blood = heldBlood, dirt = heldDirt;
        heldBlood = heldDirt = noBlood;
        try {
            Object character = fields.character.get(creator);
            System.arraycopy(blood, 0, (float[]) fields.blood.get(character), 0, blood.length);
            System.arraycopy(dirt, 0, (float[]) fields.dirt.get(character), 0, dirt.length);
            String picture = (String) fields.skin.get(character);
            paint(skin.result, picture, blood, dirt, List.of());
        } catch (IOException | ReflectiveOperationException | RuntimeException e) {
            giveUp(e);
        }
    }

    /** A garment that is painted on the skin. skin: texture id of the clean skin; underCoat: what the coats over a skirt hide of its panels, or null. */
    record Garment(String path, int skin, byte[] underCoat) {
    }

    /** What the game is about to paint on our own skin, null for an item with its own mesh or on a skin that isn't ours. */
    static Garment onOurSkin(ModelInstanceTextureCreator creator, Object item) throws ReflectiveOperationException {
        Fields f = fields(creator);
        String skin = (String) f.skin.get(f.character.get(creator));
        if (f.instance.get(item) != null || meshFor(skin) == null) return null;
        String picture = (String) f.picture.get(item);
        return new Garment(picture, id(skin), isSkirt(picture, skin) ? underCoat(f, (List<?>) f.items.get(creator), item) : null);
    }

    /** Something the game paints on our own skin that may be a face, with the graphics number of its picture. */
    record Face(String path, int picture, boolean female) {
    }

    static Face faceOnOurSkin(ModelInstanceTextureCreator creator, Object item) throws ReflectiveOperationException {
        Fields f = fields(creator);
        String skin = (String) f.skin.get(f.character.get(creator)), picture = (String) f.picture.get(item);
        if (f.instance.get(item) != null || picture == null || meshFor(skin) == null || OTHER_FACE.matcher(picture).find()) return null;
        int texture = id(picture);
        return texture == 0 ? null : new Face(picture, texture, skin.contains("RVF_F_"));
    }

    private static boolean isSkirt(String picture, String skin) {
        Boolean known = skirts.get(picture);
        if (known != null) return known;
        Matcher ours = OURS.matcher(skin);
        SkirtPanels panels = ours.matches() ? SkirtPanels.of(ours.group(1)) : null;
        int texture = id(picture);
        if (panels == null || texture == 0) return false;
        boolean skirt = panels.carry(StainPainter.Pixels.of(texture));
        skirts.put(picture, skirt);
        return skirt;
    }

    /** The game lists the outermost piece first. */
    private static byte[] underCoat(Fields f, List<?> items, Object skirt) throws ReflectiveOperationException {
        byte[] all = null;
        for (int i = 0; i < items.size() && items.get(i) != skirt; i++) {
            ModelMesh mesh = meshOf(f, items.get(i));
            byte[] map = mesh == null ? null : SkirtPanels.coveredBy(mesh.getPath().getPath());
            if (map == null) continue;
            if (all == null) all = map.clone();
            else for (int k = 0; k < map.length; k++) if ((map[k] & 0xFF) > (all[k] & 0xFF)) all[k] = map[k];
        }
        return all;
    }

    private static ModelMesh meshOf(Fields f, Object item) throws ReflectiveOperationException {
        ModelInstance instance = (ModelInstance) f.instance.get(item);
        ModelMesh mesh = instance == null || instance.model == null ? null : instance.model.mesh;
        return mesh == null || mesh.getPath() == null ? null : mesh;
    }

    /** True while a picture is on its way to the graphics card, or a coat over a skirt is loading, which shows what it hides. The game goes on showing the clothes from before. */
    public static boolean waits(ModelInstanceTextureCreator creator) {
        if (broken || creator.isRendered()) return false;
        try {
            Fields f = fields(creator);
            if (!pictureOnItsWay(f, creator) && !coatLoading(f, creator)) return false;
        } catch (ReflectiveOperationException | RuntimeException e) {
            giveUp(e);
            return false;
        }
        long now = System.nanoTime(), since = waiting.computeIfAbsent(creator, c -> now);
        if (now - since > FORGOTTEN) waiting.put(creator, since = now);
        return now - since < PATIENCE;
    }

    /** The game calls a picture ready as soon as it has read the file. The graphics card gets it, and gives it a number, a frame later. */
    private static boolean pictureOnItsWay(Fields f, ModelInstanceTextureCreator creator) throws ReflectiveOperationException {
        Object character = f.character.get(creator);
        String skin = (String) f.skin.get(character);
        if (meshFor(skin) == null) return false;
        if (onItsWay(skin) || stainOnItsWay("BloodOverlay", (float[]) f.blood.get(character)) || stainOnItsWay("GrimeOverlay", (float[]) f.dirt.get(character))) return true;
        List<?> items = (List<?>) f.allItems.get(creator);
        for (int i = 0; i < items.size(); i++) if (onItsWay((String) f.picture.get(items.get(i)))) return true;
        return redrawnOnItsWay(f, items);
    }

    /** The game only asks for the pictures it knows of, so this also asks for the ones that take their place on our heads. */
    private static boolean redrawnOnItsWay(Fields f, List<?> items) throws ReflectiveOperationException {
        String head = null;
        for (int i = 0; i < items.size() && head == null; i++) {
            String picture = (String) f.picture.get(items.get(i));
            if (f.instance.get(items.get(i)) != null && picture != null && picture.contains("RVFHead_")) head = picture;
        }
        if (detailMap(head) == null) return false;
        for (int i = 0; i < items.size(); i++) {
            String picture = redrawn((String) f.picture.get(items.get(i)));
            Texture texture = picture == null ? null : shared(picture);
            if (texture != null && !texture.isFailure() && !drawable(texture)) return true;
        }
        return false;
    }

    private static boolean stainOnItsWay(String overlay, float[] amounts) {
        if (!any(amounts)) return false;
        for (int i = 0; i < amounts.length; i++) if (amounts[i] > 0 && onItsWay(BLOOD + CharacterSmartTexture.MaskFiles[i] + ".png")) return true;
        return onItsWay(BLOOD + overlay + ".png");
    }

    private static boolean onItsWay(String picture) {
        Texture texture = picture == null || picture.isEmpty() ? null : shared(picture);
        return texture != null && texture.isReady() && texture.getID() < 0;
    }

    private static boolean drawable(Texture texture) {
        return texture != null && texture.isReady() && texture.getID() > 0;
    }

    private static boolean isLoading(ModelMesh mesh) {
        String path = mesh.getPath().getPath();
        return Garments.fits(path) && !SkirtPanels.knows(path) && !mesh.isReady() && !mesh.isFailure();
    }

    private static boolean coatLoading(Fields f, ModelInstanceTextureCreator creator) throws ReflectiveOperationException {
        String skin = (String) f.skin.get(f.character.get(creator));
        if (meshFor(skin) == null) return false;
        boolean loading = false;
        List<?> items = (List<?>) f.allItems.get(creator);
        for (int i = 0; i < items.size(); i++) {
            Object item = items.get(i);
            ModelMesh mesh = meshOf(f, item);
            if (mesh != null) loading |= isLoading(mesh);
            else if (loading && f.instance.get(item) == null && isSkirt((String) f.picture.get(item), skin)) return true;
        }
        return false;
    }

    /** The game has finished body and clothes. A head has its own layout, so what lies on the face goes over now. */
    public static void afterAll(ModelInstanceTextureCreator creator) {
        PaintedCloth.painted();
        if (creator.isRendered()) waiting.remove(creator);
        if (broken || !creator.isRendered()) return;
        try {
            Fields f = fields(creator);
            List<?> items = (List<?>) f.items.get(creator);
            Object character = f.character.get(creator);
            if (meshFor((String) f.skin.get(character)) != null && ((ModelInstance) f.body.get(character)).tex instanceof CharacterSmartTexture body && body.result != null) {
                SmallerCopies.make(body.result);
            }
            for (int i = 0; i < items.size(); i++) {
                Object item = items.get(i);
                ModelInstance instance = (ModelInstance) f.instance.get(item);
                String picture = (String) f.picture.get(item);
                if (instance != null && picture.contains("RVFHead_") && meshFor(picture) != null) head(f, character, items, instance, picture);
            }
        } catch (IOException | ReflectiveOperationException | RuntimeException e) {
            giveUp(e);
        }
    }

    private static void head(Fields f, Object character, List<?> items, ModelInstance instance, String picture)
        throws IOException, ReflectiveOperationException {
        float[] blood = (float[]) f.blood.get(character), dirt = (float[]) f.dirt.get(character);
        List<StainPainter.Paint> paints = new ArrayList<>();
        for (int i = items.size() - 1; i >= 0; i--) {
            Object item = items.get(i);
            if (f.instance.get(item) == null) add(paints, (String) f.picture.get(item), (ImmutableColor) f.tint.get(item), f.hue.getFloat(item), picture);
        }
        Texture clean = shared(picture);
        if (!drawable(clean)) return;
        if (paints.isEmpty() && !any(blood) && !any(dirt) || !StainPainter.ready()) return;
        if (!(instance.tex instanceof ItemSmartTexture stained && stained.result != null)) {
            ItemSmartTexture made = new ItemSmartTexture(null);
            made.add(clean);
            made.calculate();
            made.clear();
            if (made.result == null) return;
            instance.tex = made;
        }
        Texture painted = ((ItemSmartTexture) instance.tex).result;
        paint(painted, picture, blood, dirt, paints);
        SmallerCopies.make(painted);
    }

    private static void add(List<StainPainter.Paint> to, String picture, ImmutableColor tint, float hue, String head) throws IOException {
        if (OTHER_FACE.matcher(picture).find()) return;
        ImmutableColor color = tint == null ? ImmutableColor.white : tint;
        File map = detailMap(head);
        String redrawn = map == null ? null : redrawn(picture);
        Texture forOurHeads = redrawn == null ? null : shared(redrawn);
        if (drawable(forOurHeads)) {
            to.add(new StainPainter.Paint(forOurHeads.getID(), map, color.r, color.g, color.b, hue, Edge.AS_DRAWN));
            return;
        }
        Texture texture = shared(picture);
        if (!drawable(texture)) return;
        Reach reach = reaching.get(picture);
        if (reach == null) reaching.put(picture, reach = StainPainter.reach(meshFor(head), texture.getID()));
        boolean hairs = picture.contains("Stubble"), soft = picture.contains("shadow"), drawn = picture.contains("MakeUp");
        if (reach == Reach.NOTHING || reach == Reach.WHOLE_FACE && !drawn) return;
        to.add(new StainPainter.Paint(texture.getID(), null, color.r, color.g, color.b, hue, hairs ? Edge.HAIRS : drawn && !soft ? Edge.CRISP : Edge.SOFT));
    }

    private static void paint(Texture onto, String picture, float[] blood, float[] dirt, List<StainPainter.Paint> paints) throws IOException {
        Texture clean = shared(picture);
        if (onto == null || !drawable(clean)) return;
        StainPainter.lastError();
        StainPainter.paint(new StainPainter.Job(onto.getID(), clean.getID(), onto.getWidth(), meshFor(picture),
            id(BLOOD + "BloodOverlay.png"), parts(blood), id(BLOOD + "GrimeOverlay.png"), parts(dirt), paints));
        int error = StainPainter.lastError();
        if (error != GL11.GL_NO_ERROR) throw new IllegalStateException("graphics error " + error);
    }

    private static List<StainPainter.Part> parts(float[] amounts) {
        List<StainPainter.Part> parts = new ArrayList<>();
        for (int i = 0; i < amounts.length; i++) {
            int mask = amounts[i] > 0 ? id(BLOOD + CharacterSmartTexture.MaskFiles[i] + ".png") : 0;
            if (mask != 0) parts.add(new StainPainter.Part(mask, amounts[i]));
        }
        return parts;
    }

    private static int id(String picture) {
        Texture texture = shared(picture);
        return drawable(texture) ? texture.getID() : 0;
    }

    private static Texture shared(String picture) {
        return Texture.getSharedTexture(picture, ModelManager.instance.getTextureFlags());
    }

    private static boolean any(float[] amounts) {
        for (float amount : amounts) if (amount > 0) return true;
        return false;
    }

    static boolean hasDetails(String head) {
        return head != null && map("details", head).isFile();
    }

    private static File meshFor(String picture) {
        return mapFor(picture, "stains", meshes);
    }

    private static File detailMap(String head) {
        return mapFor(head, "details", detailMaps);
    }

    private static File mapFor(String picture, String folder, Map<String, File> known) {
        return picture == null || !picture.contains("RVF") ? null : known.computeIfAbsent(picture, name -> {
            Matcher ours = OURS.matcher(name);
            return ours.matches() ? map(folder, ours.group(1)) : new File("");
        }) instanceof File file && file.isFile() ? file : null;
    }

    private static File map(String folder, String body) {
        return new File(ZomboidFileSystem.instance.getString("media/RVFBodyModel/" + folder + "/" + body + ".bin"));
    }

    /** The picture that takes this one's place on our heads, null when there is none. */
    private static String redrawn(String picture) {
        if (picture == null || !picture.contains("RVFFaces")) return null;
        String other = redrawn.computeIfAbsent(picture, name -> {
            Matcher detail = DETAIL.matcher(name);
            String path = detail.matches() ? detail.group(1) + "Heads" + detail.group(2) : "";
            return !path.isEmpty() && new File(ZomboidFileSystem.instance.getString(path)).isFile() ? path : "";
        });
        return other.isEmpty() ? null : other;
    }

    private static Fields fields(Object creator) throws ReflectiveOperationException {
        if (fields == null) fields = Fields.find(creator);
        return fields;
    }

    private static void giveUp(Exception e) {
        broken = true;
        heldBlood = heldDirt = noBlood;
        System.out.println("[RVFBodyModel] could not paint blood on our skins, the game paints it from now on: " + e);
        e.printStackTrace(System.out);
    }
}
