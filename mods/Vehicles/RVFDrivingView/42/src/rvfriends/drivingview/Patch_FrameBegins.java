package rvfriends.drivingview;

import me.zed_0xff.zombie_buddy.Patch;
import viewpoint.core.Frame;
import zombie.characters.IsoGameCharacter;

@Patch(className = "viewpoint.FrameFill", methodName = "fill")
public class Patch_FrameBegins {
    @Patch.OnEnter
    public static void enter(@Patch.Argument(0) Frame frame, @Patch.Argument(1) long number,
            @Patch.Argument(4) IsoGameCharacter player) {
        DrivingView.frameBegins(frame, number, player);
    }
}
