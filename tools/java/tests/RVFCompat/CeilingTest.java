import java.lang.reflect.Array;
import java.lang.reflect.Field;
import java.lang.reflect.Method;

import zombie.ZomboidFileSystem;
import zombie.characters.IsoPlayer;
import zombie.iso.IsoCell;

/** Ceiling Lights' own roof search on deep levels, patched by the real ZombieBuddy: CeilingTest zomboid-folder */
public class CeilingTest {
    private static final double[] LAMP = {5570.5, 12463.5};
    private static boolean failed;
    private static Method over;
    private static Field broken, searched;

    public static void main(String[] args) throws Exception {
        ZomboidFileSystem.instance.setCacheDir(args[0]);
        ZomboidFileSystem.instance.init();
        ZomboidFileSystem.instance.loadMods("default");

        Class<?> roofs = Class.forName("ceilinglights.Roofs");
        over = roofs.getMethod("over", Object.class, int.class, int.class, double[].class);
        broken = opened(roofs, "broken");
        searched = opened(roofs, "cached");
        IsoCell cell = (IsoCell) ((sun.misc.Unsafe) opened(sun.misc.Unsafe.class, "theUnsafe").get(null)).allocateInstance(IsoCell.class);
        IsoPlayer.numPlayers = 0;

        search(cell, 0, 2, 3);
        search(cell, -1, 1, 2);
        search(cell, -2, 0, 1);
        search(cell, -3, -1, 0);
        search(cell, -4, -2, 0);
        search(cell, -17, -15, 0);
        search(cell, 0, 2, 3);
        System.exit(failed ? 1 : 0);
    }

    private static void search(IsoCell cell, int lampLevel, int ceilingLevel, int levels) throws Exception {
        searched.set(null, null);
        Object found = over.invoke(null, cell, lampLevel, ceilingLevel, LAMP);
        Object list = searched.get(null);
        String what = "lamp on level " + lampLevel + ", ceiling on level " + ceilingLevel + ": ";
        check(what + "roof heights still on", !broken.getBoolean(null), true);
        check(what + "no roof found", found == null, true);
        check(what + "levels searched", list == null ? 0 : Array.getLength(list), levels);
    }

    private static Field opened(Class<?> owner, String name) throws Exception {
        Field field = owner.getDeclaredField(name);
        field.setAccessible(true);
        return field;
    }

    private static void check(String what, Object got, Object want) {
        boolean ok = want.equals(got);
        failed |= !ok;
        System.out.println((ok ? "ok    " : "FAIL  ") + what + (ok ? "" : ": " + got + ", expected " + want));
    }
}
