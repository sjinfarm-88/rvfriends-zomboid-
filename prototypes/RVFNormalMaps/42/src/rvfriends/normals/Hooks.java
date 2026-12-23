package rvfriends.normals;

public final class Hooks {
    private static final DrawMarker MARKER = new DrawMarker();
    private static volatile boolean off;

    private Hooks() {
    }

    public static String shaderSource(String file, String source) {
        return off || source == null ? source : ShaderEdits.apply(file, source);
    }

    public static void texturesFound(Object sources, Object draws) {
        if (off || !ShaderEdits.ready()) {
            return;
        }
        try {
            MARKER.mark(sources, draws);
        } catch (Throwable problem) {
            off = true;
            Log.failed("marking the models' maps", problem);
        }
    }
}
