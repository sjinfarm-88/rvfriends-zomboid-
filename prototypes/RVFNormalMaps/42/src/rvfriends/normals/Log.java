package rvfriends.normals;

final class Log {
    private Log() {
    }

    static void say(String text) {
        System.out.println("[RVFNormalMaps] " + text);
    }

    static void failed(String doing, Throwable cause) {
        say("switched off: " + doing + ": " + cause);
        cause.printStackTrace(System.out);
    }
}
