package rvfriends.normals;

import org.lwjgl.opengl.GL;
import org.lwjgl.opengl.GL20;

/** Asks the graphics driver once whether it takes our shader lines. */
final class DriverTrial {
    private static volatile Boolean refused;

    private DriverTrial() {
    }

    static boolean refused() {
        return Boolean.TRUE.equals(refused);
    }

    /** Viewpoint also reads shaders ahead on a thread that cannot draw: nobody can be asked there yet. */
    static synchronized boolean refuses(String vertex, String fragment) {
        if (refused == null && canDraw()) {
            String problem = problem(vertex, fragment);
            refused = problem != null;
            if (problem != null) {
                Log.say("the graphics driver refuses our lines, so Viewpoint's shaders stay as they are: " + problem);
            }
        }
        return refused();
    }

    private static boolean canDraw() {
        try {
            GL.getCapabilities();
            return true;
        } catch (IllegalStateException nothingToDrawOn) {
            return false;
        }
    }

    private static String problem(String vertex, String fragment) {
        int program = GL20.glCreateProgram();
        int[] shaders = {GL20.glCreateShader(GL20.GL_VERTEX_SHADER), GL20.glCreateShader(GL20.GL_FRAGMENT_SHADER)};
        String[] sources = {vertex, fragment};
        StringBuilder said = new StringBuilder();
        for (int i = 0; i < shaders.length; i++) {
            GL20.glShaderSource(shaders[i], sources[i]);
            GL20.glCompileShader(shaders[i]);
            said.append(GL20.glGetShaderInfoLog(shaders[i]));
            GL20.glAttachShader(program, shaders[i]);
        }
        GL20.glLinkProgram(program);
        said.append(GL20.glGetProgramInfoLog(program));
        boolean taken = GL20.glGetProgrami(program, GL20.GL_LINK_STATUS) != 0;
        for (int shader : shaders) {
            GL20.glDeleteShader(shader);
        }
        GL20.glDeleteProgram(program);
        return taken ? null : said.toString().strip();
    }
}
