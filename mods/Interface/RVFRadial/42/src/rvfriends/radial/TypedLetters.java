package rvfriends.radial;

import org.lwjglx.input.Keyboard;
import se.krka.kahlua.integration.annotations.LuaMethod;

public final class TypedLetters {
    private static volatile boolean ignoreCapsLock;

    public TypedLetters() {
    }

    @LuaMethod(name = "RVFRadial_ignoreCapsLock", global = true)
    public static void ignoreCapsLock(boolean ignore) {
        ignoreCapsLock = ignore;
    }

    public static char typed(char letter) {
        if (!ignoreCapsLock) return letter;
        boolean shift = Keyboard.isKeyDown(Keyboard.KEY_LSHIFT) || Keyboard.isKeyDown(Keyboard.KEY_RSHIFT);
        return withoutCapsLock(letter, shift);
    }

    // Only a to z go up with Shift: on some keyboards Shift types another small letter (Swiss: Shift and ü is è).
    public static char withoutCapsLock(char letter, boolean shift) {
        if (!shift) return Character.isUpperCase(letter) ? Character.toLowerCase(letter) : letter;
        return letter >= 'a' && letter <= 'z' ? Character.toUpperCase(letter) : letter;
    }
}
