package rvfriends.roofeaves;

import java.lang.invoke.MethodHandle;
import java.lang.invoke.MethodHandles;
import java.lang.reflect.Method;

import viewpoint.packs.ModelPacks;
import viewpoint.packs.PackBind;
import viewpoint.world.RoofPieces;
import zombie.iso.IsoObject;
import zombie.iso.sprite.IsoSprite;

/** Adds the model of a tile to the chunk that Viewpoint is gathering. */
final class Picture {
    private static MethodHandle ready, place;

    static void add(IsoSprite tile, Spot spot) throws Throwable {
        add(tile, ModelPacks.bind(tile), spot);
    }

    static void addTurnedRound(IsoSprite tile, Spot spot) throws Throwable {
        PackBind bind = ModelPacks.bind(tile);
        if (bind == null) return;
        float turn = (float) Math.toDegrees(Math.atan2(bind.sin, bind.cos)) + 180f;
        add(tile, new PackBind(bind.model, turn, -bind.x, -bind.y, bind.z, bind.scale), spot);
    }

    /** While a model is still being read, Viewpoint notes that here and gathers the chunk again once it is there. */
    private static void add(IsoSprite tile, PackBind bind, Spot spot) throws Throwable {
        if (bind == null) return;
        if (place == null) {
            ready = method("ready", PackBind.class);
            place = method("place", IsoObject.class, PackBind.class, IsoSprite.class, float.class, float.class, float.class, int.class, int.class);
        }
        if ((boolean) ready.invoke(bind)) place.invoke((IsoObject) null, bind, tile, spot.x(), spot.y(), spot.height(), spot.square(), 0);
    }

    private static MethodHandle method(String name, Class<?>... takes) throws ReflectiveOperationException {
        Method method = Class.forName("viewpoint.world.PackGather", false, RoofPieces.class.getClassLoader()).getDeclaredMethod(name, takes);
        method.setAccessible(true);
        return MethodHandles.lookup().unreflect(method);
    }

    private Picture() {}
}
