package rvfriends.ui;

import java.lang.reflect.Field;
import java.util.Collections;
import java.util.Map;
import java.util.WeakHashMap;

import org.joml.Matrix4f;
import org.joml.Vector3f;
import se.krka.kahlua.integration.annotations.LuaMethod;
import zombie.vehicles.BaseVehicle;
import zombie.worldMap.UIWorldMap;
import zombie.worldMap.WorldMapRenderer;

public final class MapView {
    private static final Map<WorldMapRenderer, float[]> VIEWS = Collections.synchronizedMap(new WeakHashMap<>());
    private static Field rendererField;
    private static Field yawField;
    private static boolean yawLookedUp;

    public MapView() {
    }

    static WorldMapRenderer rendererOf(UIWorldMap map) {
        try {
            if (rendererField == null) {
                rendererField = UIWorldMap.class.getDeclaredField("renderer");
                rendererField.setAccessible(true);
            }
            return (WorldMapRenderer) rendererField.get(map);
        } catch (ReflectiveOperationException | RuntimeException e) {
            return null;
        }
    }

    @LuaMethod(name = "RVFUI_setMapView", global = true)
    public static boolean setMapView(UIWorldMap map, double turn, double tilt) {
        WorldMapRenderer renderer = map == null ? null : rendererOf(map);
        if (renderer == null) return false;
        VIEWS.put(renderer, new float[] { (float) turn, (float) tilt });
        return true;
    }

    @LuaMethod(name = "RVFUI_clearMapView", global = true)
    public static void clearMapView(UIWorldMap map) {
        WorldMapRenderer renderer = map == null ? null : rendererOf(map);
        if (renderer != null) VIEWS.remove(renderer);
    }

    @LuaMethod(name = "RVFUI_cameraYaw", global = true)
    public static Double cameraYaw() {
        if (!yawLookedUp) {
            yawLookedUp = true;
            try {
                yawField = Class.forName("viewpoint.input.Look").getField("yaw");
            } catch (ReflectiveOperationException | RuntimeException | LinkageError e) {
                yawField = null;
            }
        }
        if (yawField == null) return null;
        try {
            return ((Number) yawField.get(null)).doubleValue();
        } catch (ReflectiveOperationException | RuntimeException e) {
            return null;
        }
    }

    @LuaMethod(name = "RVFUI_vehicleYaw", global = true)
    public static Double vehicleYaw(BaseVehicle vehicle) {
        if (vehicle == null) return null;
        Vector3f forward = vehicle.getForwardVector(new Vector3f());
        if (forward.x * forward.x + forward.z * forward.z < 1e-6f) return null;
        return Math.atan2(forward.z, forward.x);
    }

    static void apply(WorldMapRenderer renderer, Matrix4f modelView) {
        float[] view = VIEWS.get(renderer);
        if (view == null || modelView == null) return;
        modelView.rotateX(view[1]).rotateZ(view[0]);
    }
}
