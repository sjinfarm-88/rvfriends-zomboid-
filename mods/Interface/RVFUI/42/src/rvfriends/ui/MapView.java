package rvfriends.ui;

import java.lang.reflect.Field;
import java.util.Arrays;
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
    private static final String[] VIEW_NAMES = { "enabled", "thirdPerson", "cameraX", "cameraY", "frameFovY" };
    private static final Field[] VIEW_FIELDS = new Field[VIEW_NAMES.length];
    private static boolean viewLookedUp;
    private static Field arcField;
    private static boolean arcLookedUp;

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
        return numberIn(yawField);
    }

    private static Double numberIn(Field field) {
        if (field == null) return null;
        try {
            Object value = field.get(null);
            if (value instanceof Boolean flag) return flag ? 1.0 : 0.0;
            return ((Number) value).doubleValue();
        } catch (ReflectiveOperationException | RuntimeException e) {
            return null;
        }
    }

    @LuaMethod(name = "RVFUI_viewValue", global = true)
    public static Double viewValue(String name) {
        if (!viewLookedUp) {
            viewLookedUp = true;
            try {
                Class<?> view = Class.forName("viewpoint.core.View");
                for (int i = 0; i < VIEW_NAMES.length; i++) VIEW_FIELDS[i] = view.getField(VIEW_NAMES[i]);
            } catch (ReflectiveOperationException | RuntimeException | LinkageError e) {
                Arrays.fill(VIEW_FIELDS, null);
            }
        }
        for (int i = 0; i < VIEW_NAMES.length; i++) {
            if (VIEW_NAMES[i].equals(name)) return numberIn(VIEW_FIELDS[i]);
        }
        return null;
    }

    @LuaMethod(name = "RVFUI_visionArc", global = true)
    public static Double visionArc() {
        if (!arcLookedUp) {
            arcLookedUp = true;
            try {
                arcField = Class.forName("zombie.iso.LightingJNI").getDeclaredField("visionConeLerp");
                arcField.setAccessible(true);
            } catch (ReflectiveOperationException | RuntimeException | LinkageError e) {
                arcField = null;
            }
        }
        return numberIn(arcField);
    }

    @LuaMethod(name = "RVFUI_vehicleYaw", global = true)
    public static Double vehicleYaw(BaseVehicle vehicle) {
        if (vehicle == null) return null;
        Vector3f forward = vehicle.getForwardVector(new Vector3f());
        if (forward.x * forward.x + forward.z * forward.z < 1e-6f) return null;
        return Math.atan2(forward.z, forward.x);
    }

    public static void apply(WorldMapRenderer renderer, Matrix4f modelView) {
        float[] view = VIEWS.get(renderer);
        if (view == null || modelView == null) return;
        modelView.rotateX(view[1]).rotateZ(view[0]);
    }
}
