package rvfriends.heldfix;

/** ZombieBuddy runs main() when the mod loads; the patches in this package are applied right after. */
public class Main {
    public static final String VERSION = "1.0.1";

    public static void main(String[] args) {
        System.out.println(HeldItems.TAG + VERSION + " loaded: the inventory 3D character draws held items the way the game"
            + " draws them in the world (model size and hold point from the model script, held-bag models, weapon parts).");
    }
}
