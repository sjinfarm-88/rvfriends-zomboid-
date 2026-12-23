import java.lang.reflect.Constructor;
import java.lang.reflect.Field;
import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Method;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

import viewpoint.light.LampFixture;
import viewpoint.render.FrameContext;
import viewpoint.render.SceneData;
import zombie.ZomboidFileSystem;
import zombie.core.TilePropertyAliasMap;
import zombie.core.properties.PropertyContainer;
import zombie.iso.IsoCell;
import zombie.iso.IsoLightSource;
import zombie.iso.SpriteDetails.IsoFlagType;
import zombie.iso.objects.IsoLightSwitch;
import zombie.iso.sprite.IsoSprite;

/** Neon lamps in the real Viewpoint, patched by the real ZombieBuddy: NeonTest zomboid-folder */
public class NeonTest {
    private static final int LAMP = 20, STRENGTH = 7, RISE = 10;
    private static final float WALL_RISE = 2.0f, STREET_RISE = 3.6f, LOW_TUBE = 0.10f, HIGH_TUBE = 2.39f;
    private static boolean failed;

    public static void main(String[] args) throws Exception {
        Class<?> sources = Class.forName("viewpoint.light.LightSources");
        ZomboidFileSystem.instance.setCacheDir(args[0]);
        ZomboidFileSystem.instance.init();
        ZomboidFileSystem.instance.loadMods("default");

        TilePropertyAliasMap.instance.Generate(new HashMap<>(Map.of(
            "CustomName", new ArrayList<>(List.of("Neon Light", "Neon Sign", "Light")), "FasciaEdge", new ArrayList<>(List.of("North")))));

        Method fixture = sources.getDeclaredMethod("fixture", IsoCell.class, IsoLightSource.class);
        fixture.setAccessible(true);
        check("neon tube on a roof's west edge", fixture.invoke(null, null, lamp("Neon Light", IsoFlagType.attachedW, false)), new LampFixture(0.15f, 0.5f, LOW_TUBE));
        check("neon tube on a roof's corner", fixture.invoke(null, null, lamp("Neon Light", IsoFlagType.attachedSE, false)), new LampFixture(0.5f, 0.5f, LOW_TUBE));
        IsoLightSource high = lamp("Neon Light", IsoFlagType.attachedN, false);
        high.switches.get(0).getProperties().set("FasciaEdge", "North");
        check("neon tube under the edge of the floor above", fixture.invoke(null, null, high), new LampFixture(0.5f, 0.15f, HIGH_TUBE));
        check("neon sign", fixture.invoke(null, null, lamp("Neon Sign", IsoFlagType.attachedW, false)), new LampFixture(0.15f, 0.5f, WALL_RISE));
        check("wall lamp", fixture.invoke(null, null, lamp("Light", IsoFlagType.attachedW, false)), new LampFixture(0.15f, 0.5f, WALL_RISE));
        check("wall lamp without a name", fixture.invoke(null, null, lamp(null, IsoFlagType.attachedW, false)), new LampFixture(0.15f, 0.5f, WALL_RISE));
        check("street lamp", fixture.invoke(null, null, lamp("Light", null, true)), new LampFixture(0.5f, 0.5f, STREET_RISE));

        Class<?> neon = Class.forName("rvfriends.compat.NeonLamps");
        Method before = neon.getMethod("beforeAir", Object.class), after = neon.getMethod("afterAir", Object.class);
        FrameContext frame = frame(WALL_RISE, LOW_TUBE, STREET_RISE, HIGH_TUBE);
        frame.scene.night = 1f;
        before.invoke(null, frame);
        check("street and wall lamps in the air", List.of(strength(frame, 0), strength(frame, 2)), List.of(1f, 1f));
        check("neon in the air at night is weaker", strength(frame, 1) > 0f && strength(frame, 1) < 0.5f && strength(frame, 3) == strength(frame, 1), true);
        float atNight = strength(frame, 1);
        after.invoke(null, frame);
        check("strengths after the air is drawn", strengths(frame), List.of(1f, 1f, 1f, 1f));
        frame.scene.night = 0f;
        before.invoke(null, frame);
        check("neon in the air by day is weaker still", strength(frame, 1) < atNight, true);
        after.invoke(null, frame);
        check("strengths after a day's frame", strengths(frame), List.of(1f, 1f, 1f, 1f));

        Method air = null;
        for (Method m : Class.forName("viewpoint.render.VolumePass", false, NeonTest.class.getClassLoader()).getDeclaredMethods()) {
            if (m.getName().equals("air")) air = m;
        }
        air.setAccessible(true);
        drawAir(air, frame);
        check("strengths after drawing stopped with an error", strengths(frame), List.of(1f, 1f, 1f, 1f));

        Field off = neon.getDeclaredField("off");
        off.setAccessible(true);
        check("still on", off.getBoolean(null), false);
        frame.scene = scene(new float[]{LOW_TUBE}, 7);
        drawAir(air, frame);
        check("switches itself off when Viewpoint keeps its lamps in another form", off.getBoolean(null), true);
        check("neon tube once switched off", fixture.invoke(null, null, lamp("Neon Light", IsoFlagType.attachedW, false)), new LampFixture(0.15f, 0.5f, WALL_RISE));
        System.exit(failed ? 1 : 0);
    }

    private static IsoLightSource lamp(String name, IsoFlagType edge, boolean street) {
        IsoLightSwitch lightSwitch = new IsoLightSwitch((IsoCell) null);
        lightSwitch.sprite = new IsoSprite();
        PropertyContainer properties = lightSwitch.sprite.getProperties();
        if (name != null) properties.set("CustomName", name);
        if (edge != null) properties.set(edge);
        lightSwitch.streetLight = street;
        IsoLightSource light = new IsoLightSource(0, 0, 1, 1f, 1f, 1f, 3);
        light.switches.add(lightSwitch);
        return light;
    }

    private static FrameContext frame(float... rises) throws Exception {
        Constructor<?> made = FrameContext.class.getDeclaredConstructors()[0];
        made.setAccessible(true);
        FrameContext frame = (FrameContext) made.newInstance(new Object[made.getParameterCount()]);
        frame.scene = scene(rises, LAMP);
        return frame;
    }

    private static SceneData scene(float[] rises, int floatsPerLamp) throws Exception {
        SceneData scene = new SceneData();
        if (floatsPerLamp != LAMP) {
            Field lights = SceneData.class.getField("lights");
            lights.setAccessible(true);
            lights.set(scene, new float[scene.lightKeys.length * floatsPerLamp]);
        }
        scene.lightCount = rises.length;
        for (int i = 0; i < rises.length && floatsPerLamp == LAMP; i++) {
            scene.lights[i * LAMP + STRENGTH] = 1f;
            scene.lights[i * LAMP + RISE] = rises[i];
        }
        return scene;
    }

    private static void drawAir(Method air, FrameContext frame) throws Exception {
        try {
            air.invoke(null, null, frame, null);
            check("drawing without a graphics card stops", false, true);
        } catch (InvocationTargetException expected) {
        }
    }

    private static float strength(FrameContext frame, int lamp) {
        return frame.scene.lights[lamp * LAMP + STRENGTH];
    }

    private static List<Float> strengths(FrameContext frame) {
        return List.of(strength(frame, 0), strength(frame, 1), strength(frame, 2), strength(frame, 3));
    }

    private static void check(String what, Object got, Object want) {
        boolean ok = want.equals(got);
        failed |= !ok;
        System.out.println((ok ? "ok    " : "FAIL  ") + what + (ok ? "" : ": " + got + ", expected " + want));
    }
}
