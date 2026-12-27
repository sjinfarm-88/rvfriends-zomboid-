package rvfriends.normals;

final class ShaderEdits {
    static final int WALL_UNIT = 61, SMALL_UNIT = 62, LARGE_UNIT = 63;
    static final int LARGE = 128;
    static final int SURFACE = 64;
    /** Viewpoint uses the flag bits up to 15 (the last are lib/wall_clip.glsl); the map number travels above them. */
    static final int FLAG_SHIFT = 16;

    private static final String VERTEX = "model.vert", MODEL = "model_gbuffer.frag", VEHICLE = "vehicle_gbuffer.frag", WALL = "gbuffer.frag";
    private static final String MARK = "vRvfMap", WALL_MARK = "uRvfWallMaps";
    private static final String MAIN = "void main() {";
    private static final String NORMAL_OUT = "  gNormal = gNormalPack(n,";
    private static final String VEHICLE_SNOW = "  float snow = lamp ?";
    private static final String SURFACE_OUT = "  rvfSurfaceOut(n, %s);\n";
    private static final String RESOLVED = "  Surface s = resolve(c, vLocal, vNormal, vFill, vFlags, vPos, uEye, face);\n";
    private static final String WALL_BENT = "  if (uModels != 0) s.normal = rvfWallRelief(s.normal);\n";
    private static final String LIT_SIDE = "n = litSide(n, face, vPos, uEye);";
    private static final String FADE = "vec4 fade = uDraws[record + FADE];";

    private static final String VERSION = "#version 330\n", EXTENSION = "#extension GL_ARB_shading_language_420pack : enable\n";
    private static final String VERTEX_OUTPUTS = "flat out int vRvfMap;\nout vec2 vRvfUv;\n";
    private static final String VERTEX_VALUES = "vRvfMap = int(indices.w) >> " + FLAG_SHIFT + ";\n  vRvfUv = aUv;\n  ";

    private static final String BENT = """
            vec3 rvfBent(vec3 n, vec2 uvDx, vec2 uvDy, vec2 bend) {
              vec3 posDx = dFdx(vPos), posDy = dFdy(vPos);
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
              float rise = sqrt(max(1.0 - dot(bend, bend), 0.0025));
              return normalize(tangent * bend.x - bitangent * bend.y + n * rise);
            }
            """;

    private static final String RELIEF = BENT + """
            flat in int vRvfMap;
            in vec2 vRvfUv;
            const float RVF_GLOWS = 0.9, RVF_USUAL = 0.72;
            layout(binding = %4$d) uniform sampler2DArray uRvfSmallMaps;
            layout(binding = %5$d) uniform sampler2DArray uRvfLargeMaps;
            vec2 rvfOwn = vec2(-1.0);
            vec3 rvfRelief(vec3 n) {
              vec2 uvDx = dFdx(vRvfUv), uvDy = dFdy(vRvfUv);
              if (vRvfMap <= 0) return n;
              bool large = (vRvfMap & %1$d) != 0;
              vec3 at = vec3(vRvfUv, float((vRvfMap & %2$d) - 1));
              if ((vRvfMap & %3$d) != 0) {
                vec3 next = at + vec3(0.0, 0.0, 1.0);
                rvfOwn = (large ? textureLod(uRvfLargeMaps, next, 0.0) : textureLod(uRvfSmallMaps, next, 0.0)).rg;
                if (rvfOwn.r < RVF_GLOWS) rvfOwn = (large ? textureGrad(uRvfLargeMaps, next, uvDx, uvDy) : textureGrad(uRvfSmallMaps, next, uvDx, uvDy)).rg;
              }
              vec2 bend = (large ? textureGrad(uRvfLargeMaps, at, uvDx, uvDy) : textureGrad(uRvfSmallMaps, at, uvDx, uvDy)).rg * 2.0 - 1.0;
              return rvfBent(n, uvDx, uvDy, bend);
            }
            void rvfSurfaceOut(vec3 n, bool bare) {
              vec3 nDx = dFdx(n), nDy = dFdy(n);
              if (rvfOwn.r < 0.0 || !bare) return;
              if (rvfOwn.r >= RVF_GLOWS) {
                gAlbedo.a = MATERIAL_GLOW;
                return;
              }
            #ifdef RVF_SURFACES
              if (isPaint(gAlbedo.a)) return;
              float rough = rvfOwn.r * %6$s;
              bool metal = rvfOwn.g > 0.5;
              if (!metal && rough > RVF_USUAL) return;
              float a = rough * rough, spread = min(0.5 * (dot(nDx, nDx) + dot(nDy, nDy)), 0.18);
              gAlbedo.a = rvfMaterial(sqrt(sqrt(min(a * a + spread, 1.0))), metal);
            #endif
            }
            """.formatted(LARGE, SURFACE - 1, SURFACE, SMALL_UNIT, LARGE_UNIT, 255F / NormalImage.ROUGHEST);

    private static final String WALL_RELIEF = BENT + """
            layout(binding = %1$d) uniform sampler2D uRvfWallMaps;
            vec3 rvfWallRelief(vec3 n) {
              vec2 uvDx = dFdx(vUv), uvDy = dFdy(vUv);
              if (textureSize(uRvfWallMaps, 0).x == 1) return n;
              vec2 bend = textureGrad(uRvfWallMaps, vUv, uvDx, uvDy).rg;
              vec3 bent = rvfBent(n, uvDx, uvDy, bend);
              return bend == vec2(0.0) ? n : bent;
            }
            """.formatted(WALL_UNIT);

    /** Viewpoint draws nothing when one of its own fails to compile. */
    private static final String TRIAL_VERTEX = VERSION + VERTEX_OUTPUTS
            + "in vec4 indices;\nin vec2 aUv;\nout vec3 vPos;\nvoid main() {\n  " + VERTEX_VALUES + "vPos = indices.xyz;\n  gl_Position = indices;\n}\n";
    private static final String TRIAL_FRAGMENT = VERSION + EXTENSION + "in vec3 vPos;\nout vec4 gAlbedo;\nconst float MATERIAL_GLOW = 0.25;\nbool isPaint(float m) { return m > 0.6; }\n"
            + SurfaceEdits.SURFACES + RELIEF + "void main() {\n  vec3 n = rvfRelief(normalize(vPos));\n  gAlbedo = vec4(n, 1.0);\n" + SURFACE_OUT.formatted("vPos.x > 0.0") + "}\n";

    private static final String WALL_TRIAL_VERTEX = VERSION + "in vec4 indices;\nout vec2 vUv;\nout vec3 vPos;\n"
            + "void main() {\n  vUv = indices.xy;\n  vPos = indices.xyz;\n  gl_Position = indices;\n}\n";
    private static final String WALL_TRIAL_FRAGMENT = VERSION + EXTENSION + "in vec2 vUv;\nin vec3 vPos;\nout vec4 gAlbedo;\n"
            + WALL_RELIEF + "void main() {\n  gAlbedo = vec4(rvfWallRelief(normalize(vPos)), 1.0);\n}\n";

    private static final DriverTrial MODELS_TRIAL = new DriverTrial(TRIAL_VERTEX, TRIAL_FRAGMENT);
    private static final DriverTrial WALLS_TRIAL = new DriverTrial(WALL_TRIAL_VERTEX, WALL_TRIAL_FRAGMENT);

    private static volatile boolean vertexReady, modelReady, vehicleReady, wallReady;

    private ShaderEdits() {
    }

    static boolean ready() {
        return !MODELS_TRIAL.refused() && vertexReady && (modelReady || vehicleReady);
    }

    static boolean wallsReady() {
        return !WALLS_TRIAL.refused() && wallReady;
    }

    static String apply(String file, String source) {
        boolean wall = file.equals(WALL);
        if (!wall && !file.equals(VERTEX) && !file.equals(MODEL) && !file.equals(VEHICLE) || source.contains(wall ? WALL_MARK : MARK)) {
            return SurfaceEdits.apply(file, source);
        }
        if ((wall ? WALLS_TRIAL : MODELS_TRIAL).refuses()) {
            return source;
        }
        boolean vertex = file.equals(VERTEX);
        String edited = vertex ? editVertex(source) : wall ? editWall(source) : vertexReady ? editFragment(source) : null;
        if (vertex) {
            vertexReady = edited != null;
        } else if (wall) {
            wallReady = edited != null;
        } else if (file.equals(MODEL)) {
            modelReady = edited != null;
        } else {
            vehicleReady = edited != null;
        }
        Log.say(file + (edited == null ? " is not the version this add-on knows: left as it is" : " can take normal maps"));
        return edited == null ? source : edited;
    }

    private static String editVertex(String source) {
        return SurfaceEdits.once(source, MAIN) && SurfaceEdits.once(source, FADE)
                ? source.replace(FADE, VERTEX_VALUES + FADE).replace(MAIN, VERTEX_OUTPUTS + MAIN)
                : null;
    }

    private static String editFragment(String source) {
        if (!source.startsWith(VERSION) || !SurfaceEdits.once(source, MAIN) || !SurfaceEdits.once(source, LIT_SIDE) || !SurfaceEdits.once(source, NORMAL_OUT)) {
            return null;
        }
        boolean snowy = SurfaceEdits.once(source, VEHICLE_SNOW);
        String extended = VERSION + EXTENSION + source.substring(VERSION.length());
        return extended.replace(LIT_SIDE, LIT_SIDE + "\n  n = rvfRelief(n);").replace(MAIN, RELIEF + MAIN).replace(NORMAL_OUT, SURFACE_OUT.formatted(snowy ? "!lamp && snow < 0.5" : "true") + NORMAL_OUT);
    }

    private static String editWall(String source) {
        if (!source.startsWith(VERSION) || !SurfaceEdits.once(source, MAIN) || !SurfaceEdits.once(source, RESOLVED)) {
            return null;
        }
        String extended = VERSION + EXTENSION + source.substring(VERSION.length());
        return extended.replace(RESOLVED, RESOLVED + WALL_BENT).replace(MAIN, WALL_RELIEF + MAIN);
    }
}
