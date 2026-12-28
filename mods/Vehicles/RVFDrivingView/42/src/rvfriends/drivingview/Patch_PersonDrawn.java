package rvfriends.drivingview;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.characters.IsoGameCharacter;

/** Forced by Viewpoint: it draws whoever sits in a vehicle along with everybody else, not with the vehicle. */
@Patch(className = "viewpoint.models.ModelCapture", methodName = "capture")
public class Patch_PersonDrawn {
    @Patch.OnEnter
    public static void enter(@Patch.Argument(2) IsoGameCharacter person) {
        DrivingView.personBegins(person);
    }

    @Patch.OnExit
    public static void exit() {
        DrivingView.personEnds();
    }
}
