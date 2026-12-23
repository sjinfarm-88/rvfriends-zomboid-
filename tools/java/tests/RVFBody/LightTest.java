import java.lang.reflect.Field;
import java.util.ArrayList;
import java.util.Arrays;

import zombie.ZomboidFileSystem;
import zombie.characters.IsoGameCharacter.TorchInfo;
import zombie.characters.IsoPlayer;
import zombie.inventory.InventoryItem;
import zombie.inventory.types.HandWeapon;
import zombie.iso.Vector2;
import zombie.scripting.objects.Item;

/** The real game and ZombieBuddy with RVF Body: LightTest zomboid-folder */
public class LightTest {
    private static sun.misc.Unsafe unsafe;
    private static boolean failed;

    public static void main(String[] args) throws Exception {
        Field f = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
        f.setAccessible(true);
        unsafe = (sun.misc.Unsafe) f.get(null);
        ZomboidFileSystem files = ZomboidFileSystem.instance;
        files.setCacheDir(args[0]);
        files.init();
        files.loadMods(new ArrayList<>(Arrays.asList("ZombieBuddy", "RVFBody")));

        Class<?> light = Class.forName("rvfriends.body.BladeLight");
        light.getMethod("colour", String.class, double.class, double.class, double.class).invoke(null, "RVFBody.ElvenDagger", .4, .8, 1.0);
        check("the elven dagger lights in its own colour", colour("RVFBody.ElvenDagger"), "0.40 0.80 1.00");
        check("a torch keeps the game's warm light", colour("Base.Torch"), "1.00 0.82 0.71");
        System.exit(failed ? 1 : 0);
    }

    private static String colour(String type) throws Exception {
        IsoPlayer player = (IsoPlayer) unsafe.allocateInstance(IsoPlayer.class);
        put(player, "forwardDirection", new Vector2(1, 0));
        HandWeapon item = (HandWeapon) unsafe.allocateInstance(HandWeapon.class);
        put(item, "fullType", type);
        put(item, "scriptItem", unsafe.allocateInstance(Item.class));
        TorchInfo info = TorchInfo.alloc().set(player, (InventoryItem) item);
        return String.format("%.2f %.2f %.2f", info.r, info.g, info.b);
    }

    private static void put(Object target, String name, Object value) throws Exception {
        for (Class<?> c = target.getClass(); c != null; c = c.getSuperclass()) {
            for (Field f : c.getDeclaredFields()) {
                if (f.getName().equals(name)) {
                    unsafe.putObject(target, unsafe.objectFieldOffset(f), value);
                    return;
                }
            }
        }
        throw new NoSuchFieldException(name);
    }

    private static void check(String what, String got, String want) {
        boolean ok = want.equals(got);
        failed |= !ok;
        System.out.println((ok ? "ok    " : "FAIL  ") + what + (ok ? "" : ": " + got + ", expected " + want));
    }
}
