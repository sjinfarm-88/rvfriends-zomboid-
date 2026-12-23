import java.lang.reflect.Field;
import java.util.ArrayList;
import java.util.Arrays;

import zombie.ZomboidFileSystem;
import zombie.characters.IsoPlayer;
import zombie.characters.animals.AnimalDefinitions;
import zombie.characters.animals.IsoAnimal;
import zombie.characters.animals.behavior.BaseAnimalBehavior;
import zombie.characters.animals.datas.AnimalData;
import zombie.core.properties.PropertyContainer;
import zombie.iso.IsoGridSquare;

/** Whether the real game's deer notices a player two tiles off: CalmTest zomboid-folder */
public class CalmTest {
    private static sun.misc.Unsafe unsafe;
    private static boolean failed;

    static class Deer extends IsoAnimal {
        static IsoGridSquare square;
        static AnimalData data;

        Deer() {
            super(null);
        }

        @Override
        public boolean isWild() {
            return true;
        }

        @Override
        public IsoGridSquare getCurrentSquare() {
            return square;
        }

        @Override
        public AnimalData getData() {
            return data;
        }
    }

    static class Walker extends IsoPlayer {
        static boolean running;

        Walker() {
            super(null);
        }

        @Override
        public IsoGridSquare getCurrentSquare() {
            return Deer.square;
        }

        @Override
        public boolean isGhostMode() {
            return false;
        }

        @Override
        public boolean isDead() {
            return false;
        }

        @Override
        public boolean isRunning() {
            return running;
        }

        @Override
        public boolean isSprinting() {
            return false;
        }

        @Override
        public boolean isAiming() {
            return false;
        }

        @Override
        public boolean isPlayerMoving() {
            return false;
        }
    }

    public static void main(String[] args) throws Exception {
        Field f = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
        f.setAccessible(true);
        unsafe = (sun.misc.Unsafe) f.get(null);
        ZomboidFileSystem files = ZomboidFileSystem.instance;
        files.setCacheDir(args[0]);
        files.init();
        files.loadMods(new ArrayList<>(Arrays.asList("ZombieBuddy", "RVFBody")));

        Deer.square = make(IsoGridSquare.class);
        put(Deer.square, "properties", new PropertyContainer());
        Deer.data = make(AnimalData.class);
        IsoPlayer walker = make(Walker.class);
        Class<?> calm = Class.forName("rvfriends.body.AnimalCalm");

        check("a stranger two tiles off is noticed", notices(walker), true);
        calm.getMethod("set", IsoPlayer.class, double.class).invoke(null, walker, .6);
        check("a wood elf two tiles off is not", notices(walker), false);
        Walker.running = true;
        check("a running elf is noticed", notices(walker), true);
        Walker.running = false;
        calm.getMethod("set", IsoPlayer.class, double.class).invoke(null, walker, 0.0);
        check("with the setting off the elf is a stranger", notices(walker), true);
        System.exit(failed ? 1 : 0);
    }

    // The game puts the player in spottedChr before the deer runs. Running itself needs a loaded world, so it may fail here.
    private static boolean notices(IsoPlayer walker) throws Exception {
        Deer deer = make(Deer.class);
        put(deer, "adef", make(AnimalDefinitions.class));
        put(deer, "geneticDisorder", new ArrayList<String>());
        BaseAnimalBehavior behaviour = make(BaseAnimalBehavior.class);
        put(behaviour, "parent", deer);
        try {
            behaviour.spotted(walker, false, 2F);
        } catch (RuntimeException e) {
            if (deer.spottedChr == null) throw e;
        }
        return deer.spottedChr == walker;
    }

    @SuppressWarnings("unchecked")
    private static <T> T make(Class<T> type) throws InstantiationException {
        return (T) unsafe.allocateInstance(type);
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

    private static void check(String what, boolean got, boolean want) {
        failed |= got != want;
        System.out.println((got == want ? "ok    " : "FAIL  ") + what);
    }
}
