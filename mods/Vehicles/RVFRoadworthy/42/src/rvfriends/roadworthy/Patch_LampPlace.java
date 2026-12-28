package rvfriends.roadworthy;

import me.zed_0xff.zombie_buddy.Patch;
import viewpoint.light.LampFixture;
import zombie.iso.IsoLightSource;

@Patch(className = "viewpoint.light.LightSources", methodName = "fixture")
public class Patch_LampPlace {
    @Patch.OnExit
    public static void exit(@Patch.Argument(1) IsoLightSource light, @Patch.Return(readOnly = false) LampFixture fixture) {
        fixture = Lamps.fixture(light, fixture);
    }
}
