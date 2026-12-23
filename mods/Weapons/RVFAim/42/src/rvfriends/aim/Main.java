package rvfriends.aim;

public class Main {
    public static final String VERSION = "0.2.1";
    private static final String[] PATCHED = {
        "viewpoint.input.Look", "viewpoint.render.ArmsTurn", "viewpoint.render.AddonDraws", "viewpoint.gunplay.Gunplay", "viewpoint.gunplay.ShotDebug", "viewpoint.camera.Impulses",
        "viewpoint.core.View", "viewpoint.camera.AddonLayers", "zombie.characters.component.CharacterInputComponent"};

    public static void main(String[] args) {
        for (String name : PATCHED) {
            try {
                Class.forName(name, false, Main.class.getClassLoader());
            } catch (Throwable problem) {
                Aim.stop("finding " + name, problem);
            }
        }
        Aim.loaded(VERSION);
    }
}
