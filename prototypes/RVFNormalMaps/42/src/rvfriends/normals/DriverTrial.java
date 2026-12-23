package rvfriends.normals;

import org.lwjgl.opengl.GL;
import org.lwjgl.opengl.GL20;

/** Our lines in the smallest shaders that hold them all: asks the graphics driver once whether it takes them. */
final class DriverTrial {
    private final String vertex, fragment;
    private volatile Boolean refused;

    DriverTrial(String vertex, String fragment) {
        this.vertex = vertex;
        this.fragment = fragment;
    }

    boolean refused() {
        return Boolean.TRUE.equals(refused);
    }

    /** Viewpoint also reads shaders ahead on a thread that cannot draw: nobody can be asked there yet. */
    synchronized boolean refuses() {
        if (refused == null && canDraw()) {
            String problem = problem();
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

    private String problem() {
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
