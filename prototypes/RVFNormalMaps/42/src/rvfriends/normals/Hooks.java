package rvfriends.normals;

import java.lang.invoke.MethodHandles;
import java.lang.invoke.VarHandle;
import viewpoint.render.ModelDraws;
import viewpoint.render.PackData;
import zombie.core.textures.Texture;

public final class Hooks {
    private static final DrawMarker MARKER = new DrawMarker();
    private static final SmallerCopies COPIES = new SmallerCopies();
    private static final WallMaps WALLS = new WallMaps(MapStore.READER);
    private static volatile boolean mapsOff, copiesOff, wallsOff;
    private static VarHandle drawn;

    private Hooks() {
    }

    public static String shaderSource(String file, String source) {
        return mapsOff || source == null ? source : ShaderEdits.apply(file, source);
    }

    public static void texturesFound(Object sources, Object found) {
        if (!mapsOff && ShaderEdits.ready()) {
            try {
                MARKER.mark(sources, found);
            } catch (Throwable problem) {
                mapsOff = true;
                Log.failed("normal maps", problem);
            }
        }
        if (!copiesOff) {
            try {
                COPIES.frame(drawnBy(sources), ((ModelDraws) found).count());
            } catch (Throwable problem) {
                failedCopies(problem);
            }
        }
    }

    public static void pictureRepainted(Texture picture) {
        if (!copiesOff && picture != null) {
            try {
                COPIES.repainted(picture.getID());
            } catch (Throwable problem) {
                failedCopies(problem);
            }
        }
    }

    public static void pictureDeleted(int id) {
        if (!copiesOff && id > 0) {
            try {
                COPIES.deleted(id);
            } catch (Throwable problem) {
                failedCopies(problem);
            }
        }
    }

    public static void wallPicturePlaced(PackData picture, int page, Object corner) {
        if (!wallsOff) {
            try {
                WALLS.placed(picture, page, (int[]) corner);
            } catch (Throwable problem) {
                failedWalls(problem);
            }
        }
    }

    public static void wallPageUsed(int page, int texture) {
        if (!wallsOff && ShaderEdits.wallsReady()) {
            try {
                WALLS.used(page, texture);
            } catch (Throwable problem) {
                failedWalls(problem);
            }
        }
    }

    private static void failedWalls(Throwable problem) {
        wallsOff = true;
        Log.failed("normal maps on walls", problem);
    }

    private static void failedCopies(Throwable problem) {
        copiesOff = true;
        Log.failed("smaller copies", problem);
    }

    private static Texture[] drawnBy(Object sources) throws ReflectiveOperationException {
        if (drawn == null) {
            drawn = MethodHandles.privateLookupIn(sources.getClass(), MethodHandles.lookup()).findVarHandle(sources.getClass(), "drawn", Texture[].class);
        }
        return (Texture[]) drawn.get(sources);
    }
}
