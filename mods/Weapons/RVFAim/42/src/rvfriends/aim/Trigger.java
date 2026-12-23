package rvfriends.aim;

import viewpoint.core.View;
import zombie.characters.CharacterInputMode;
import zombie.characters.IsoPlayer;
import zombie.characters.component.CharacterInputComponent;
import zombie.characters.skills.PerkFactory.Perks;
import zombie.inventory.types.HandWeapon;

/** Reads the right mouse button and decides whether the sights should be up. Runs on the game's thread. */
final class Trigger {
    static final long QUICK_CLICK_NANOS = 300_000_000L;

    static volatile boolean raise;
    static volatile boolean moving, twoHanded;
    static volatile double raiseSeconds = 0.3;

    private static boolean wanted, wantedBefore, down, forced;
    private static long pressedAt;
    private static HandWeapon held;

    static void update(CharacterInputComponent input) {
        IsoPlayer player = IsoPlayer.players[0];
        if (player == null || player.getCharacterInputComponent() != input) return;
        if (!Settings.ON.get() || !View.enabled || View.thirdPerson || input.getInputMode() != CharacterInputMode.KEYBOARD
                || player.isDead() || player.getVehicle() != null) {
            lower(input);
            return;
        }
        HandWeapon weapon = player.getUseHandWeapon();
        if (weapon != held) {
            wanted = false;
            held = weapon;
        }
        if (weapon == null || !weapon.isRanged() || !weapon.isAimedFirearm() || weapon.getWeaponPart("Scope") != null) {
            lower(input);
            return;
        }
        click(input.isAimKeyDownInternal(), System.nanoTime());
        if (player.isRunning() || player.isSprinting() || GunModel.refused()) wanted = false;
        boolean free = !player.hasTimedActions() && !player.isClimbing() && !player.isDoShove();
        moving = player.isPlayerMoving();
        twoHanded = weapon.isTwoHandWeapon();
        raiseSeconds = Settings.handling().raiseSeconds(twoHanded, player.getPerkLevel(Perks.Aiming));
        raise = wanted && free && player.isAiming();
        if (wanted && free || Aim.raised() > 0) {
            input.setForceAim(true);
            forced = true;
        } else if (CharacterInputComponent.Options.isToggleToAim()) {
            input.setForceAim(false);
        }
    }

    private static void click(boolean pressed, long now) {
        if (pressed && !down) {
            pressedAt = now;
            wantedBefore = wanted;
        } else if (pressed && now - pressedAt > QUICK_CLICK_NANOS) {
            wanted = false;
        } else if (!pressed && down && now - pressedAt <= QUICK_CLICK_NANOS) {
            wanted = !wantedBefore;
            if (wanted) GunModel.lookAgain();
        }
        down = pressed;
    }

    static void lower(CharacterInputComponent input) {
        wanted = raise = down = false;
        if (forced) input.setForceAim(false);
        forced = false;
    }

    private Trigger() {}
}
