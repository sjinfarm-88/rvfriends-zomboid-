package rvfriends.compat;

public class Main {
    public static final String VERSION = "1.3.0";

    public static void main(String[] args) {
        System.out.println(CallSiteFixes.TAG + VERSION + " loaded: " + CallSiteFixes.install());
        VersionCaps.switchOn();
    }
}
