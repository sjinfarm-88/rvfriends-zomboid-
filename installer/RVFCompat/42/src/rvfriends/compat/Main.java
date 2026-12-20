package rvfriends.compat;

public class Main {
    public static final String VERSION = "1.2.1";

    public static void main(String[] args) {
        System.out.println(CallSiteFixes.TAG + VERSION + " loaded: " + CallSiteFixes.install());
        VersionCaps.switchOn();
    }
}
