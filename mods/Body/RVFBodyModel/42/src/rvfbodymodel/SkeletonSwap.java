package rvfbodymodel;

import java.util.concurrent.locks.ReentrantLock;
import zombie.characters.IsoGameCharacter;
import zombie.characters.IsoPlayer;

/** The game exchanges a character's skeleton wherever it first notices another body. Two of its threads doing that at once hand the old one back twice, or wait for each other for good. */
public final class SkeletonSwap {
    private static final ReentrantLock oneAtATime = new ReentrantLock();

    private SkeletonSwap() {
    }

    public static void enter(IsoGameCharacter chr) {
        if (mayChangeBody(chr)) oneAtATime.lock();
    }

    public static void leave(IsoGameCharacter chr) {
        if (mayChangeBody(chr)) oneAtATime.unlock();
    }

    private static boolean mayChangeBody(IsoGameCharacter chr) {
        return chr instanceof IsoPlayer && !chr.isAnimal();
    }
}
