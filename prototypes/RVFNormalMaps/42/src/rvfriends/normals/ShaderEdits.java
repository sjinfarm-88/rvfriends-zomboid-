package rvfriends.normals;

final class ShaderEdits {
    static final int SMALL_UNIT = 62, LARGE_UNIT = 63;
    /** Set in the number of a map that is in the array of the larger size. */
    static final int LARGE = 128;
    /** Set in the number of a map whose next layer marks shining places. */
    static final int SHINES = 64;
    /** Viewpoint uses the flag bits up to 15 (the last are lib/wall_clip.glsl); the map number travels above them. */
    static final int FLAG_SHIFT = 16;

    private static final String VERTEX = "model.vert", MODEL = "model_gbuffer.frag", VEHICLE = "vehicle_gbuffer.frag";
    private static final String MARK = "vRvfMap";
    private static final String MAIN = "void main() {";
    private static final String NORMAL_OUT = "  gNormal = gNormalPack(n,";
    private static final String SHINE_OUT = "  if (rvfShines) gAlbedo.a = MATERIAL_GLOW;\n";
    private static final String LIT_SIDE = "n = litSide(n, face, vPos, uEye);";
    private static final String FADE = "vec4 fade = uDraws[record + FADE];";

    private static final String VERSION = "#version 330\n", EXTENSION = "#extension GL_ARB_shading_language_420pack : enable\n";
    private static final String VERTEX_OUTPUTS = "flat out int vRvfMap;\nout vec2 vRvfUv;\n";
    private static final String VERTEX_VALUES = "vRvfMap = int(indices.w) >> " + FLAG_SHIFT + ";\n  vRvfUv = aUv;\n  ";

    private static final String RELIEF = """
            flat in int vRvfMap;
            in vec2 vRvfUv;
            layout(binding = %4$d) uniform sampler2DArray uRvfSmallMaps;
            layout(binding = %5$d) uniform sampler2DArray uRvfLargeMaps;
            bool rvfShines = false;
            vec3 rvfRelief(vec3 n) {
              vec2 uvDx = dFdx(vRvfUv), uvDy = dFdy(vRvfUv);
              vec3 posDx = dFdx(vPos), posDy = dFdy(vPos);
              if (vRvfMap <= 0) return n;
              bool large = (vRvfMap & %1$d) != 0;
              vec3 at = vec3(vRvfUv, float((vRvfMap & %2$d) - 1));
              if ((vRvfMap & %3$d) != 0) {
                vec3 next = at + vec3(0.0, 0.0, 1.0);
                rvfShines = (large ? textureLod(uRvfLargeMaps, next, 0.0) : textureLod(uRvfSmallMaps, next, 0.0)).r > 0.5;
              }
              vec3 awayY = cross(posDy, n), awayX = cross(n, posDx);
              float side = dot(posDx, awayY) < 0.0 ? -1.0 : 1.0;
              vec3 alongU = (awayY * uvDx.x + awayX * uvDy.x) * side;
              vec3 alongV = (awayY * uvDx.y + awayX * uvDy.y) * side;
              float hand = dot(cross(alongU, alongV), n) < 0.0 ? -1.0 : 1.0;
              vec3 tangent = cross(alongV, n) * hand;
              float longest = dot(tangent, tangent);
              if (longest <= 0.0) return n;
              tangent *= inversesqrt(longest);
              vec3 bitangent = cross(n, tangent) * hand;
              vec2 bend = (large ? textureGrad(uRvfLargeMaps, at, uvDx, uvDy) : textureGrad(uRvfSmallMaps, at, uvDx, uvDy)).rg * 2.0 - 1.0;
              float rise = sqrt(max(1.0 - dot(bend, bend), 0.0025));
              return normalize(tangent * bend.x - bitangent * bend.y + n * rise);
            }
            """.formatted(LARGE, SHINES - 1, SHINES, SMALL_UNIT, LARGE_UNIT);

    /** Our lines in the smallest shaders that hold them all: Viewpoint draws nothing when one of its own fails to compile. */
    private static final String TRIAL_VERTEX = VERSION + VERTEX_OUTPUTS
            + "in vec4 indices;\nin vec2 aUv;\nout vec3 vPos;\nvoid main() {\n  " + VERTEX_VALUES + "vPos = indices.xyz;\n  gl_Position = indices;\n}\n";
    private static final String TRIAL_FRAGMENT = VERSION + EXTENSION + "in vec3 vPos;\nout vec4 gAlbedo;\nconst float MATERIAL_GLOW = 0.25;\n"
            + RELIEF + "void main() {\n  gAlbedo = vec4(rvfRelief(normalize(vPos)), 1.0);\n" + SHINE_OUT + "}\n";

    private static volatile boolean vertexReady, modelReady, vehicleReady;

    private ShaderEdits() {
    }

    static boolean ready() {
        return !DriverTrial.refused() && vertexReady && (modelReady || vehicleReady);
    }

    static String apply(String file, String source) {
        if (!file.equals(VERTEX) && !file.equals(MODEL) && !file.equals(VEHICLE) || source.contains(MARK)) {
            return source;
        }
        if (DriverTrial.refuses(TRIAL_VERTEX, TRIAL_FRAGMENT)) {
            return source;
        }
        boolean vertex = file.equals(VERTEX);
        String edited = vertex ? editVertex(source) : vertexReady ? editFragment(source) : null;
        if (vertex) {
            vertexReady = edited != null;
        } else if (file.equals(MODEL)) {
            modelReady = edited != null;
        } else {
            vehicleReady = edited != null;
        }
        Log.say(file + (edited == null ? " is not the version this add-on knows: left as it is" : " can take normal maps"));
        return edited == null ? source : edited;
    }

    private static String editVertex(String source) {
        return once(source, MAIN) && once(source, FADE)
                ? source.replace(FADE, VERTEX_VALUES + FADE).replace(MAIN, VERTEX_OUTPUTS + MAIN)
                : null;
    }

    private static String editFragment(String source) {
        if (!source.startsWith(VERSION) || !once(source, MAIN) || !once(source, LIT_SIDE) || !once(source, NORMAL_OUT)) {
            return null;
        }
        String extended = VERSION + EXTENSION + source.substring(VERSION.length());
        return extended.replace(LIT_SIDE, LIT_SIDE + "\n  n = rvfRelief(n);").replace(MAIN, RELIEF + MAIN).replace(NORMAL_OUT, SHINE_OUT + NORMAL_OUT);
    }

    private static boolean once(String source, String part) {
        int at = source.indexOf(part);
        return at >= 0 && source.indexOf(part, at + 1) < 0;
    }
}
