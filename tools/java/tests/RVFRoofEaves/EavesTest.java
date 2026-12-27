import java.awt.image.BufferedImage;
import java.lang.reflect.Constructor;
import java.lang.reflect.Field;
import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Method;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import javax.imageio.ImageIO;

import viewpoint.packs.ModelPacks;
import viewpoint.render.PackData;
import viewpoint.render.PackModel;
import zombie.ZomboidFileSystem;
import zombie.iso.IsoCell;
import zombie.iso.IsoDirections;
import zombie.iso.IsoGridSquare;
import zombie.iso.IsoObject;
import zombie.iso.SpriteDetails.IsoFlagType;
import zombie.iso.sprite.IsoSprite;
import zombie.iso.sprite.IsoSpriteManager;

/** Edge boards in the real Viewpoint, patched by the real ZombieBuddy, on plain stand-in models: EavesTest zomboid-folder models-folder */
public class EavesTest {
    private static final String WEST_BOARD = "roofs_accents_01_18", NORTH_BOARD = "roofs_accents_01_17";
    private static final String WEST_ROOF = "roofs_01_83", NORTH_ROOF = "roofs_01_84", FRONT_ROOF = "roofs_01_5", CORNER_ROOF = "roofs_01_120";
    private static final String TALL_ROOF = "roofs_01_82", STEEP_ROOF = "roofs_30_02_18", LOW_ROOF = "roofs_30_02_17", CLAY_ROOF = "roofs_05_83", FLAT_ROOF = "roofs_01_23";
    private static final String BARN_WEST = "roofs_30_10_20", BARN_NORTH = "roofs_30_10_25", BARN_RIDGE = "roofs_30_10_104";
    private static final String STEEP_EAST = "roofs_01_36", STEEP_EAST_LOW = "roofs_01_37", STEEP_SOUTH = "roofs_01_33", STEEP_SOUTH_LOW = "roofs_01_32";
    private static final String WALL = "stand_in_wall", SIDE_WALL = "stand_in_side_wall", KNEE_WALL = "stand_in_knee", SIDE_KNEE_WALL = "stand_in_side_knee";
    private static final String ADDED_LOW_WEST = "stand_in_added_low", ADDED_STEEP_WEST = "stand_in_added_steep", ADDED_SIDE_SLOPE = "stand_in_added_side";
    private static final int X = 10, Y = 10;

    private static final int READ = 2, ON_THE_CARD = 3;
    private static final StringBuilder manifest = new StringBuilder("id=stand_ins\nname=Stand-ins\n");
    private static Path models;
    private static Method begin, object;
    private static Constructor<?> recipes;
    private static Field drawnModels, waitingModels;
    private static boolean failed;

    public static void main(String[] args) throws Exception {
        ZomboidFileSystem.instance.setCacheDir(args[0]);
        ZomboidFileSystem.instance.init();
        ZomboidFileSystem.instance.loadMods("default");
        models = Path.of(args[1]);
        openViewpoint();
        makeModels();
        below(0, 0, WALL);

        check("west edge", boards(square(WEST_ROOF)), List.of(WEST_BOARD + " x 0.38 y 0.50 height 2.45"));
        check("north edge", boards(square(NORTH_ROOF)), List.of(NORTH_BOARD + " x 0.50 y 0.35 height 2.42"));
        check("north-east corner of a roof", boards(square(CORNER_ROOF)).size(), 1);
        check("second row of a porch, two boards", boards(square(TALL_ROOF)).size(), 2);
        check("front edge", boards(square(FRONT_ROOF)), List.of());
        check("edge that rests on the wall", boards(square(LOW_ROOF)), List.of());
        check("slope that hangs far too high", boards(square(STEEP_ROOF)), List.of());

        check("edge with a wall", boards(square(WEST_ROOF, WALL)), List.of());
        check("edge with only a side wall", boards(square(WEST_ROOF, SIDE_WALL)).size(), 1);
        check("edge with a knee wall", boards(square(WEST_ROOF, KNEE_WALL)), List.of());
        check("edge with a knee wall across it", boards(square(WEST_ROOF, SIDE_KNEE_WALL)).size(), 1);
        check("edge with its own board", boards(square(WEST_ROOF, WEST_BOARD)), List.of());

        IsoGridSquare inside = square(WEST_ROOF);
        inside.setAdjacentSquare(IsoDirections.W, square(TALL_ROOF));
        check("slope that goes on in the next square", boards(inside), List.of());
        IsoGridSquare beside = square(WEST_ROOF);
        beside.setAdjacentSquare(IsoDirections.W, square("floors_exterior_street_01_14"));
        check("edge over a street", boards(beside).size(), 1);

        IsoGridSquare besideSlope = square(WEST_ROOF);
        besideSlope.setAdjacentSquare(IsoDirections.W, square(ADDED_SIDE_SLOPE));
        check("edge beside an added slope that rises past it", boards(besideSlope).size(), 1);

        IsoGridSquare besideFlat = square(WEST_ROOF);
        besideFlat.setAdjacentSquare(IsoDirections.W, square(FLAT_ROOF));
        check("edge over the flat roof of a cellar entrance", boards(besideFlat).size(), 1);
        check("clay roof with a small gap", boards(square(CLAY_ROOF)), List.of(WEST_BOARD + " x 0.38 y 0.50 height 2.26"));
        highEdges();

        PackModel board = ModelPacks.bind(WEST_BOARD).model;
        state(board, READ);
        check("board still on its way", boards(square(WEST_ROOF)), List.of());
        check("Viewpoint waits for the board", waiting(square(WEST_ROOF)).contains(board), true);
        state(board, ON_THE_CARD);

        Field off = Class.forName("rvfriends.roofeaves.EdgeBoards").getDeclaredField("off");
        off.setAccessible(true);
        check("still on", off.getBoolean(null), false);
        System.exit(failed ? 1 : 0);
    }

    private static void highEdges() throws Exception {
        below(X, Y, WALL);
        check("high edge right above its wall, two boards", boards(square(STEEP_ROOF)).size(), 2);
        below(X, Y, SIDE_WALL);
        check("high edge above a side wall", boards(square(STEEP_ROOF)), List.of());

        below(X, Y, WALL);
        IsoGridSquare goesOn = square(STEEP_ROOF);
        goesOn.setAdjacentSquare(IsoDirections.W, square(ADDED_LOW_WEST));
        check("high edge that Viewpoint Roofs has carried on", boards(goesOn), List.of());

        below(X - 1, Y, WALL);
        check("roof drawn too high, no steep side to copy", boards(roof(IsoDirections.E, STEEP_ROOF, LOW_ROOF)), List.of());
        check("barn with one steep row", boards(roof(IsoDirections.E, STEEP_ROOF, STEEP_EAST_LOW)), List.of(STEEP_EAST_LOW + " x -0.50 y 0.50 height 2.45 turned"));
        below(X - 2, Y, WALL);
        check("barn, west side", boards(roof(IsoDirections.E, BARN_WEST, BARN_RIDGE, STEEP_EAST, STEEP_EAST_LOW)),
            List.of(STEEP_EAST_LOW + " x -1.50 y 0.50 height 2.45 turned", STEEP_EAST + " x -0.50 y 0.50 height 2.45 turned"));
        IsoGridSquare filled = roof(IsoDirections.E, BARN_WEST, BARN_RIDGE, STEEP_EAST, STEEP_EAST_LOW);
        filled.setAdjacentSquare(IsoDirections.W, square(ADDED_STEEP_WEST));
        check("barn whose steep side Viewpoint Roofs has added", boards(filled), List.of());
        PackModel added = ModelPacks.bind(ADDED_STEEP_WEST).model;
        state(added, READ);
        check("Viewpoint waits for the added slope", waiting(filled).contains(added), true);
        state(added, ON_THE_CARD);
        check("barn with only half its steep side", boards(roof(IsoDirections.E, BARN_WEST, BARN_RIDGE, STEEP_EAST)), List.of());
        below(X, Y - 2, SIDE_WALL);
        check("barn, north side", boards(roof(IsoDirections.S, BARN_NORTH, STEEP_SOUTH, STEEP_SOUTH_LOW)),
            List.of(STEEP_SOUTH_LOW + " x 0.50 y -1.50 height 2.45 turned", STEEP_SOUTH + " x 0.50 y -0.50 height 2.45 turned"));
        below(X - 1, Y, WALL);
        check("barn whose wall stands elsewhere", boards(roof(IsoDirections.E, BARN_WEST, BARN_RIDGE, STEEP_EAST, STEEP_EAST_LOW)), List.of());
    }

    /** One tile on each square, from the edge of the roof onwards; returns the edge. */
    private static IsoGridSquare roof(IsoDirections towards, String... tiles) {
        IsoGridSquare edge = square(tiles[0]), last = edge;
        for (int i = 1; i < tiles.length; i++) {
            IsoGridSquare next = square(tiles[i]);
            last.setAdjacentSquare(towards, next);
            last = next;
        }
        return edge;
    }

    /** Makes the storey below empty but for one tile. */
    private static void below(int wallX, int wallY, String wall) throws Exception {
        IsoGridSquare square = square(wall);
        Field map = Class.forName("rvfriends.roofeaves.EdgeBoards").getDeclaredField("map");
        map.setAccessible(true);
        map.set(null, (IsoGridSquare.GetSquare) (x, y, z) -> x == wallX && y == wallY && z == 0 ? square : null);
    }

    private static void openViewpoint() throws Exception {
        Class<?> gather = Class.forName("viewpoint.world.PackGather"), recipe = Class.forName("viewpoint.world.Recipe");
        begin = gather.getDeclaredMethod("begin", recipe, boolean.class);
        object = gather.getDeclaredMethod("object", IsoObject.class, IsoSprite.class, float.class, float.class, float.class, int.class);
        begin.setAccessible(true);
        object.setAccessible(true);
        recipes = recipe.getConstructor(int.class);
        drawnModels = recipe.getDeclaredField("models");
        waitingModels = recipe.getDeclaredField("waiting");
        drawnModels.setAccessible(true);
        waitingModels.setAccessible(true);
        roofsFromPacks();
    }

    /** As Viewpoint Roofs does: Viewpoint itself builds no roofs, so it draws their models. */
    private static void roofsFromPacks() throws Exception {
        Class.forName("viewpoint.world.RoofGather");
        Method find = Class.forName("viewpoint.platform.LiveSettings").getDeclaredMethod("find", String.class);
        find.setAccessible(true);
        for (String setting : List.of("roofs.built", "roofs.vanilla")) {
            Object toggle = find.invoke(null, setting);
            toggle.getClass().getMethod("set", boolean.class).invoke(toggle, false);
        }
    }

    /** Sizes as Viewpoint Roofs has them, in squares from the middle of the tile. */
    private static void makeModels() throws Exception {
        ImageIO.write(new BufferedImage(4, 4, BufferedImage.TYPE_INT_ARGB), "png", models.resolve("plain.png").toFile());
        Files.writeString(models.resolve("plain.mtl"), "newmtl plain\nmap_Kd plain.png\n");
        slope(WEST_ROOF, 0.408f, 0.612f);
        slope(NORTH_ROOF, 0.408f, 0.612f);
        slope(CORNER_ROOF, 0.408f, 0.612f);
        slope(TALL_ROOF, 0.612f, 0.817f);
        slope(FRONT_ROOF, 0.408f, 0.612f);
        slope(STEEP_ROOF, 0.804f, 1.212f);
        slope(LOW_ROOF, 0f, 0.408f);
        slope(CLAY_ROOF, 0.219f, 0.522f);
        slope(FLAT_ROOF, 0.009f, 0.009f);
        slope(BARN_WEST, 1.626f, 2.09f);
        slope(BARN_NORTH, 1.617f, 2.09f);
        slope(BARN_RIDGE, 2.01f, 2.28f);
        slope(STEEP_EAST, 0.825f, 1.697f);
        slope(STEEP_EAST_LOW, 0.009f, 0.88f);
        slope(STEEP_SOUTH, 0.82f, 1.707f);
        slope(STEEP_SOUTH_LOW, 0.01f, 0.891f);
        slope(ADDED_LOW_WEST, 0f, 0.804f);
        slope(ADDED_STEEP_WEST, 0.826f, 1.707f);
        slope(ADDED_SIDE_SLOPE, 0.01f, 0.891f);
        model(WEST_BOARD, -0.4388f, -0.5325f, -0.0138f, -0.4388f, 0.5612f, 0.4902f);
        model(NORTH_BOARD, -0.5325f, -0.4075f, 0.012f, 0.5612f, -0.4075f, 0.516f);
        model(KNEE_WALL, -0.461f, -0.5f, -0.03f, -0.461f, 0.5f, 0.575f);
        model(SIDE_KNEE_WALL, -0.5f, -0.445f, -0.03f, 0.5f, -0.445f, 0.575f);
        sprite(WALL).getProperties().set(IsoFlagType.WallW);
        sprite(SIDE_WALL).getProperties().set(IsoFlagType.WallN);
        Files.writeString(models.resolve("package.properties"), manifest);
        check("Viewpoint takes the stand-in models", ModelPacks.registerPackage("EavesTest", models, "package.properties"), true);

        Method load = Class.forName("viewpoint.packs.PackLoads").getDeclaredMethod("load", java.io.File.class, Path.class);
        load.setAccessible(true);
        for (String name : IsoSpriteManager.instance.namedMap.keySet()) {
            if (ModelPacks.bind(name) == null) continue;
            PackModel model = ModelPacks.bind(name).model;
            model.read((PackData) load.invoke(null, model.obj, models.toRealPath()));
            state(model, ON_THE_CARD);
        }
    }

    private static void slope(String name, float low, float high) throws Exception {
        model(name, -0.5f, -0.5f, low, 0.5f, 0.5f, high);
    }

    private static void model(String name, float x0, float y0, float z0, float x1, float y1, float z1) throws Exception {
        String corners = String.format(Locale.ROOT, "v %f %f %f\nv %f %f %f\nv %f %f %f\nv %f %f %f\n", x0, y0, z0, x1, y1, z0, x1, y1, z1, x0, y0, z1);
        Files.writeString(models.resolve(name + ".obj"), "mtllib plain.mtl\nusemtl plain\n" + corners + "vt 0 0\nf 1/1 2/1 3/1\nf 1/1 3/1 4/1\n");
        manifest.append("model." + name + "=" + name + ".obj\nbind." + name + "=" + name + ",0,0,0,0,1\n");
        sprite(name);
    }

    private static IsoSprite sprite(String name) {
        IsoSprite sprite = IsoSpriteManager.instance.namedMap.get(name);
        if (sprite == null) sprite = IsoSpriteManager.instance.AddSprite(name);
        sprite.name = name;
        return sprite;
    }

    private static void state(PackModel model, int state) throws Exception {
        Field field = PackModel.class.getDeclaredField("state");
        field.setAccessible(true);
        field.setInt(model, state);
    }

    private static IsoGridSquare square(String... tiles) {
        IsoGridSquare square = new IsoGridSquare(null, null, X, Y, 1);
        for (String tile : tiles) {
            IsoObject object = new IsoObject((IsoCell) null);
            object.sprite = sprite(tile);
            object.square = square;
            square.getObjects().add(object);
        }
        return square;
    }

    /** The models the add-on drew for the first tile of a square. */
    private static List<String> boards(IsoGridSquare square) throws Exception {
        List<String> found = new ArrayList<>();
        List<?> drawn = (List<?>) drawnModels.get(gather(square));
        for (Object op : drawn.subList(1, drawn.size())) {
            String name = ((PackModel) field(op, "model")).obj.getName().replace(".obj", "");
            found.add(String.format(Locale.ROOT, "%s x %.2f y %.2f height %.2f", name, field(op, "dx"), field(op, "dy"), field(op, "height"))
                + ((float) field(op, "cos") < 0f ? " turned" : ""));
        }
        return found;
    }

    private static List<?> waiting(IsoGridSquare square) throws Exception {
        return (List<?>) waitingModels.get(gather(square));
    }

    private static Object gather(IsoGridSquare square) throws Exception {
        Object recipe = recipes.newInstance(1);
        begin.invoke(null, recipe, true);
        IsoObject roof = square.getObjects().get(0);
        try {
            object.invoke(null, roof, roof.getSprite(), 0.5f, 0.5f, 2.45f, 0);
        } catch (InvocationTargetException e) {
            throw new IllegalStateException(e.getCause());
        }
        return recipe;
    }

    private static Object field(Object of, String name) throws Exception {
        Field field = of.getClass().getDeclaredField(name);
        field.setAccessible(true);
        return field.get(of);
    }

    private static void check(String what, Object got, Object want) {
        boolean ok = want.equals(got);
        failed |= !ok;
        System.out.println((ok ? "ok    " : "FAIL  ") + what + (ok ? "" : ": " + got + ", expected " + want));
    }
}
