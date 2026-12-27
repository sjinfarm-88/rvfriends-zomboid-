package rvfbodymodel;

import java.util.concurrent.TimeUnit;
import java.util.concurrent.locks.ReentrantLock;
import zombie.characters.IsoGameCharacter;
import zombie.characters.IsoPlayer;
import zombie.characters.animals.IsoAnimal;

/** The game exchanges a character's skeleton wherever it first notices another body. Two of its threads doing that at once hand the old one back twice, or wait for each other for good. */
public final class SkeletonSwap {
    /** A new body may have to wait for the render thread, which must not wait here for long. */
    private static final int LONGEST_WAIT_MS = 50;
    private static final ReentrantLock oneAtATime = new ReentrantLock();

    private SkeletonSwap() {
    }

    public static void enter(IsoGameCharacter chr) {
        if (!mayChangeBody(chr) || oneAtATime.tryLock()) return;
        try {
            oneAtATime.tryLock(LONGEST_WAIT_MS, TimeUnit.MILLISECONDS);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        }
    }

    public static void leave(IsoGameCharacter chr) {
        if (mayChangeBody(chr) && oneAtATime.isHeldByCurrentThread()) oneAtATime.unlock();
    }

    private static boolean mayChangeBody(IsoGameCharacter chr) {
        return chr instanceof IsoPlayer && !(chr instanceof IsoAnimal);
    }
}
