package rvfriends.normals;

final class SurfaceEdits {
    /** What a model's own surface is allowed to be called: these numbers mean nothing to Viewpoint 0.1.7.2 (lib/materials.glsl). */
    static final String SURFACES = """
            #define RVF_SURFACES
            const float RVF_SMOOTHEST = 0.08, RVF_ROUGHEST = 0.8;
            bool rvfMetal(float material) {
              float code = material * 255.0;
              return code > 132.5 && code < 154.5 || code > 165.5 && code < 185.5;
            }
            bool rvfSurface(float material) { return rvfMetal(material) || material * 255.0 > 95.5 && material * 255.0 < 121.5; }
            float rvfRoughness(float material) {
              float code = round(material * 255.0);
              float at = code < 122.0 ? (code - 96.0) / 25.0 : (code < 155.0 ? code - 133.0 : code - 144.0) / 41.0;
              return mix(RVF_SMOOTHEST, RVF_ROUGHEST, at);
            }
            float rvfMaterial(float roughness, bool metal) {
              float share = clamp((roughness - RVF_SMOOTHEST) / (RVF_ROUGHEST - RVF_SMOOTHEST), 0.0, 1.0);
              float at = round(share * (metal ? 41.0 : 25.0));
              return (metal ? at + (at < 22.0 ? 133.0 : 144.0) : at + 96.0) / 255.0;
            }
            """;
    private static final String MODEL_FACE = "bool isModelFace(float material) { return abs(material * 255.0 - 31.0) < 0.5; }";
    private static final String MODEL_FACES = "bool isModelFace(float material) { return abs(material * 255.0 - 31.0) < 0.5 || rvfSurface(material); }";

    private static final String ROUGHNESS = "float surfaceRoughness(float material) {\n";
    private static final String OWN_ROUGHNESS = """
            #ifdef RVF_SURFACES
              if (rvfSurface(material)) return max(rvfRoughness(material), ROUGH_LEAST);
            #endif
            """;

    private static final String MAIN = "void main() {";
    private static final String F0 = "  float f0 = snow ? mix(F0_PLAIN, F0_WATER, max(soaked, state.a)) : mix(surfaceF0(albedo.a), F0_WATER, rain.puddle);\n";
    private static final String BEFORE_LEAVES = "  if (foliage) {\n    float sheen = rain.film * FOLIAGE_SHEEN;";
    private static final String METAL_F0 = """
            #ifdef RVF_SURFACES
              if (rvfMetal(albedo.a)) f0 = 1.0;
            #endif
            """;
    private static final String LAMP_GLINT = """
            #ifdef RVF_SURFACES
            const float RVF_LAMP_SIZE = 0.12, RVF_METAL_KEEPS = 0.35, RVF_METAL_LAMPS = 0.7;
            const vec3 RVF_LUMA = vec3(0.2126, 0.7152, 0.0722);
            vec3 rvfLampGlint(vec3 pos, vec3 n, vec3 v, float rough, float f0, vec3 lamps, float outdoors) {
              float brightest = max(lamps.r, max(lamps.g, lamps.b)), total = 0.0, nov = dot(n, v);
              if (brightest <= 0.0 || nov <= 0.0) return vec3(0.0);
              vec3 glint = vec3(0.0);
              LampWalk walk = lampWalk(pos);
              for (int i = 0; lampNext(walk, i);) {
                float strength = lampShadowWeight(i, pos, outdoors);
                if (strength <= 0.0) continue;
                total += strength;
                vec3 toLamp = uLightPos[i].xyz - pos;
                float away = max(length(toLamp), 0.05);
                vec3 l = toLamp / away;
                float nol = dot(n, l);
                if (nol <= 0.0) continue;
                float sine = min(RVF_LAMP_SIZE / away, 1.0), a = rough * rough, wide = min(a + 0.5 * sine, 1.0);
                float shape = ggx(sphereNoH2(n, v, l, sine), a) * (a / wide) * (a / wide) * smithHeightCorrelated(nov, nol, a);
                vec3 colour = uLightColor[i] / max(max(uLightColor[i].r, max(uLightColor[i].g, uLightColor[i].b)), 1.0e-4);
                float fresnel = schlick(f0, max(dot(v, normalize(l + v)), 0.0));
                glint += colour * (strength * nol * PI_SPECULAR * shape * fresnel * lampVisibility(i, pos, n));
              }
              return glint * min(brightest / max(total, 1.0e-4), 1.0);
            }
            #endif
            """;
    private static final String METAL_LIGHT = """
            #ifdef RVF_SURFACES
              if (rvfSurface(albedo.a)) {
                vec3 rvfSky = skyPartOf(light.rgb, engine.a), rvfLamps = max(light.rgb - rvfSky, vec3(0.0));
                spotGlint += rvfLampGlint(pos, glintN, v, max(rough, ROUGH_LEAST), f0, rvfLamps, light.a);
                if (rvfMetal(albedo.a)) {
                  float skyShare = engine.a * dot(rvfSky, RVF_LUMA) / max(dot(light.rgb, RVF_LUMA), 1.0e-4);
                  vec3 straight = albedo.rgb * (landBody() * (max(dot(n, uSunDir), 0.0) * lit) + spots);
                  vec3 around = max(full - straight, vec3(0.0));
                  full = straight * RVF_METAL_KEEPS + around * mix(RVF_METAL_LAMPS, RVF_METAL_KEEPS, clamp(skyShare, 0.0, 1.0));
                  skyGlint *= albedo.rgb;
                  bodyGlint *= albedo.rgb;
                  spotGlint *= albedo.rgb;
                }
              }
            #endif
            """;

    private static final String TRIAL_VERTEX = "#version 330\nin vec4 at;\nout vec3 pos;\nvoid main() {\n  pos = at.xyz;\n  gl_Position = at;\n}\n";
    private static final String TRIAL_FRAGMENT = """
            #version 330
            in vec3 pos;
            out vec4 fragColor;
            uniform vec4 uLightPos[48];
            uniform vec3 uLightColor[48];
            uniform vec3 uSunDir;
            const float ROUGH_LEAST = 0.08, PI_SPECULAR = 3.14159265;
            struct LampWalk { int next; };
            LampWalk lampWalk(vec3 p) { return LampWalk(0); }
            bool lampNext(inout LampWalk walk, out int i) { i = walk.next++; return i < 48; }
            float lampShadowWeight(int i, vec3 p, float outdoors) { return uLightPos[i].w - outdoors; }
            float lampVisibility(int i, vec3 p, vec3 n) { return n.x; }
            float ggx(float noh2, float a) { return noh2 * a; }
            float sphereNoH2(vec3 n, vec3 v, vec3 l, float s) { return dot(n, l) * s; }
            float smithHeightCorrelated(float nov, float nol, float a) { return nov * nol * a; }
            float schlick(float f0, float cosine) { return f0 * cosine; }
            vec3 skyPartOf(vec3 light, float share) { return light * share; }
            vec3 landBody() { return uSunDir; }
            """ + SURFACES + MODEL_FACES + "\nfloat surfaceRoughness(float material) {\n" + OWN_ROUGHNESS + "  return material;\n}\n" + LAMP_GLINT + """
            void main() {
              vec3 n = normalize(pos), v = n.yzx, glintN = n, spots = n, full = n, skyGlint = n, bodyGlint = n, spotGlint = n;
              vec4 light = vec4(pos, 1.0), engine = light, albedo = vec4(pos, rvfMaterial(pos.x, isModelFace(pos.y)));
              float rough = surfaceRoughness(albedo.a), f0 = 0.04, lit = pos.z;
            """ + METAL_F0 + METAL_LIGHT + "  fragColor = vec4(full + skyGlint + bodyGlint + spotGlint, 1.0);\n}\n";

    private static final DriverTrial TRIAL = new DriverTrial(TRIAL_VERTEX, TRIAL_FRAGMENT);

    private SurfaceEdits() {
    }

    static String apply(String file, String source) {
        if (source.contains("RVF_SURFACES")) {
            return source;
        }
        return switch (file) {
            case "lib/materials.glsl" -> put(source, MODEL_FACE, SURFACES + MODEL_FACES);
            case "lib/specular_roughness.glsl" -> put(source, ROUGHNESS, ROUGHNESS + OWN_ROUGHNESS);
            case "light.frag" -> light(source);
            default -> source;
        };
    }

    private static String light(String source) {
        if (!once(source, F0) || !once(source, BEFORE_LEAVES) || !once(source, MAIN) || TRIAL.refuses()) {
            return source;
        }
        Log.say("this shader pack's light can show metal");
        return source.replace(F0, F0 + METAL_F0).replace(BEFORE_LEAVES, METAL_LIGHT + BEFORE_LEAVES).replace(MAIN, LAMP_GLINT + MAIN);
    }

    private static String put(String source, String anchor, String lines) {
        return once(source, anchor) && !TRIAL.refuses() ? source.replace(anchor, lines) : source;
    }

    static boolean once(String source, String part) {
        int at = source.indexOf(part);
        return at >= 0 && source.indexOf(part, at + 1) < 0;
    }
}
