package rvfriends.body;

import java.lang.invoke.MethodHandles;
import java.lang.invoke.VarHandle;
import java.util.Collections;
import java.util.Map;
import java.util.WeakHashMap;
import se.krka.kahlua.integration.annotations.LuaMethod;
import zombie.characters.IsoPlayer;
import zombie.characters.animals.IsoAnimal;
import zombie.characters.animals.behavior.BaseAnimalBehavior;
import zombie.iso.IsoMovingObject;

public final class AnimalCalm {
    private static final Map<IsoPlayer, Float> CALM = Collections.synchronizedMap(new WeakHashMap<>());
    private static final VarHandle ANIMAL = animalField();

    public AnimalCalm() {
    }

    private static VarHandle animalField() {
        try {
            return MethodHandles.privateLookupIn(BaseAnimalBehavior.class, MethodHandles.lookup())
                .findVarHandle(BaseAnimalBehavior.class, "parent", IsoAnimal.class);
        } catch (ReflectiveOperationException e) {
            System.out.println("[RVFBody] wild animals can't be calmed: " + e);
            return null;
        }
    }

    @LuaMethod(name = "RVFBody_animalCalm", global = true)
    public static void set(IsoPlayer player, double calm) {
        if (calm > 0) CALM.put(player, (float) calm);
        else CALM.remove(player);
    }

    /** To a wild animal, a calm walker seems further away than they are. */
    public static float seems(BaseAnimalBehavior behaviour, IsoMovingObject other, float distance) {
        if (CALM.isEmpty() || ANIMAL == null || !(other instanceof IsoPlayer player)) return distance;
        Float calm = CALM.get(player);
        if (calm == null || player.isRunning() || player.isSprinting() || player.isAiming()) return distance;
        IsoAnimal animal = (IsoAnimal) ANIMAL.get(behaviour);
        return animal.isWild() ? distance * (1 + 2 * calm) : distance;
    }
}
