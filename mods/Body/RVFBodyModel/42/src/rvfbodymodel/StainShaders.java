package rvfbodymodel;

final class StainShaders {
    static final String WHOLE = """
        #version 330
        void main() {
            gl_Position = vec4(gl_VertexID == 1 ? 3.0 : -1.0, gl_VertexID == 2 ? 3.0 : -1.0, 0.0, 1.0);
        }
        """;

    /** The same sum as the game's own blood: the picture's outline times the part's mask, cut off by the amount. */
    static final String COVER = """
        #version 330
        uniform sampler2D uPicture;
        uniform sampler2D uMask;
        uniform float uAmount;
        uniform int uSize;
        out vec4 fColor;
        void main() {
            vec2 at = gl_FragCoord.xy / float(uSize);
            float picture = 1.0 - pow(1.0 - textureLod(uPicture, at, 0.0).a, 3.0);
            float mask = 1.0 - pow(1.0 - textureLod(uMask, at, 0.0).a, 3.0);
            float amount = clamp(uAmount, 0.02, 1.0);
            float much = clamp(picture * mask + mask * clamp(uAmount - 1.0, 0.0, 0.6), 0.0, 1.0);
            fColor = vec4(clamp(much - (1.0 - amount), 0.0, 1.0) / amount);
        }
        """;

    static final String UNFOLDED = """
        #version 330
        layout(location = 0) in vec2 aOurs;
        layout(location = 1) in vec2 aGames;
        layout(location = 2) in vec3 aPlace;
        uniform vec2 uShift;
        out vec2 vOurs;
        out vec2 vGames;
        out vec3 vPlace;
        void main() {
            vOurs = aOurs;
            vGames = aGames;
            vPlace = aPlace * 0.1;
            gl_Position = vec4(aOurs * 2.0 - 1.0 + uShift, 0.0, 1.0);
        }
        """;

    static final String STAIN = """
        #version 330
        const int BLOOD = 0;
        const int DIRT = 1;
        uniform sampler2D uPicture;
        uniform sampler2D uCover;
        uniform sampler2D uClean;
        uniform int uKind;
        uniform vec3 uTint = vec3(1.0);
        uniform float uHue = 0.0;
        uniform float uCrisp = 1.0;
        uniform int uHairs = 0;
        in vec2 vOurs;
        in vec2 vGames;
        in vec3 vPlace;
        out vec4 fColor;

        vec4 weights(float t) {
            float s = 1.0 - t;
            return vec4(s * s * s, 4.0 - 6.0 * t * t + 3.0 * t * t * t, 4.0 - 6.0 * s * s + 3.0 * s * s * s, t * t * t) / 6.0;
        }

        vec4 closer(float t) {
            return vec4(((2.0 - t) * t - 1.0) * t, (3.0 * t - 5.0) * t * t + 2.0, ((4.0 - 3.0 * t) * t + 1.0) * t, (t - 1.0) * t * t) * 0.5;
        }

        vec4 smoothly(sampler2D from, vec2 at, bool opaque) {
            ivec2 size = textureSize(from, 0);
            vec2 texel = at * vec2(size) - 0.5;
            ivec2 first = ivec2(floor(texel));
            vec2 part = fract(texel);
            vec4 wx = opaque ? weights(part.x) : closer(part.x), wy = opaque ? weights(part.y) : closer(part.y);
            vec4 sum = vec4(0.0);
            for (int y = 0; y < 4; y++) for (int x = 0; x < 4; x++) {
                vec4 c = texelFetch(from, clamp(first + ivec2(x, y) - 1, ivec2(0), size - 1), 0);
                if (!opaque) c.rgb *= c.a;
                sum += c * wx[x] * wy[y];
            }
            if (opaque) return sum;
            return clamp(vec4(sum.rgb / max(sum.a, 1e-4), sum.a), 0.0, 1.0);
        }

        float random(ivec3 p) {
            uvec3 q = uvec3(p + 32768);
            uint h = q.x * 1597334677u ^ q.y * 3812015801u ^ q.z * 2798796415u;
            h = (h ^ (h >> 15)) * 2246822519u;
            h = (h ^ (h >> 13)) * 3266489917u;
            return float((h ^ (h >> 16)) & 0xFFFFFFu) / 16777215.0;
        }

        float noise(vec3 p) {
            ivec3 i = ivec3(floor(p));
            vec3 f = fract(p);
            f = f * f * (3.0 - 2.0 * f);
            float sum = 0.0;
            for (int k = 0; k < 8; k++) {
                ivec3 c = ivec3(k & 1, (k >> 1) & 1, k >> 2);
                vec3 w = mix(1.0 - f, f, vec3(c));
                sum += random(i + c) * w.x * w.y * w.z;
            }
            return sum - 0.5;
        }

        vec3 turned(vec3 c, float by) {
            vec4 p = c.g < c.b ? vec4(c.bg, -1.0, 2.0 / 3.0) : vec4(c.gb, 0.0, -1.0 / 3.0);
            vec4 q = c.r < p.x ? vec4(p.xyw, c.r) : vec4(c.r, p.yzx);
            float d = q.x - min(q.w, q.y);
            float hue = fract(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-10)) + by);
            return q.x * mix(vec3(1.0), clamp(abs(fract(hue + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0), d / (q.x + 1e-10));
        }

        void main() {
            vec3 clean = textureLod(uClean, vOurs, 0.0).rgb;
            float broad = noise(vPlace / 9.0), mid = noise(vPlace / 3.1 + 7.0), fine = noise(vPlace / 1.1 + 19.0);
            if (uKind == BLOOD) {
                float cover = smoothly(uCover, vGames, true).r;
                float form = cover + 0.55 * broad + 0.4 * mid + 0.16 * fine;
                float pool = smoothstep(0.40, 0.47, form) * smoothstep(0.02, 0.12, cover);
                float thick = smoothstep(0.5, 0.95, form);
                float rim = smoothstep(0.40, 0.45, form) * (1.0 - smoothstep(0.47, 0.56, form));
                float drops = smoothstep(0.33, 0.36, noise(vPlace / 1.9 + 31.0)) * smoothstep(0.02, 0.3, cover + 0.25 * broad) * 0.95;
                float dense = max(pool, drops) * clamp(0.62 + 0.38 * thick + 0.18 * rim, 0.0, 1.0);
                vec3 blood = mix(clean * vec3(0.52, 0.035, 0.03), vec3(0.27, 0.012, 0.01), 0.45) * (1.0 - 0.28 * thick - 0.18 * rim);
                fColor = vec4(blood * dense, dense);
            } else if (uKind == DIRT) {
                float cover = smoothly(uCover, vGames, true).g;
                float form = cover + 0.5 * broad + 0.45 * mid + 0.35 * fine;
                float dense = 0.85 * smoothstep(0.25, 0.85, form) * smoothstep(0.02, 0.15, cover);
                vec3 grime = smoothly(uPicture, vGames, false).rgb * mix(vec3(1.0), clean, 0.35);
                fColor = vec4(grime * dense, dense);
            } else {
                vec4 paint = smoothly(uPicture, vGames, false);
                float edge = paint.a + 0.05 * noise(vPlace / 1.6) * uCrisp;
                float crisp = smoothstep(mix(0.12, 0.40, uCrisp), mix(0.75, 0.60, uCrisp), edge) * mix(1.0, 0.93 + 0.14 * noise(vPlace / 0.8), uCrisp);
                float dense = uHairs != 0 ? paint.a * clamp(1.0 + 1.6 * noise(vPlace / 0.55), 0.0, 1.5) : crisp;
                vec3 color = paint.rgb * uTint;
                if (uHue != 0.0) color = turned(color, uHue);
                color *= 0.86 + 0.2 * dot(clean, vec3(1.0 / 3.0));
                dense = clamp(dense, 0.0, 1.0);
                fColor = vec4(clamp(color, 0.0, 1.0) * dense, dense);
            }
        }
        """;

    /**
     * A garment's picture drawn larger. Its outline follows the middle line through the picture's steps, so it is smooth instead of saw-toothed.
     * Straps of one or two texels keep their width, sheer cloth stays sheer, and a thin shadow falls on the skin beside the cloth.
     */
    static final String CLOTH = """
        #version 330
        const float WIDE = 1.25;
        const float NARROW = 0.6;
        const float SHADOW = 0.25;
        const float SHADOW_REACH = 0.5;
        uniform sampler2D uPicture;
        uniform sampler2D uSkin;
        uniform sampler2D uUnderCoat;
        uniform int uSize;
        out vec4 fColor;

        vec4 closer(float t) {
            return vec4(((2.0 - t) * t - 1.0) * t, (3.0 * t - 5.0) * t * t + 2.0, ((4.0 - 3.0 * t) * t + 1.0) * t, (t - 1.0) * t * t) * 0.5;
        }

        void main() {
            ivec2 size = textureSize(uPicture, 0);
            vec2 texel = gl_FragCoord.xy * vec2(size) / float(uSize) - 0.5;
            ivec2 first = ivec2(floor(texel));
            vec2 part = fract(texel);
            vec4 wx = closer(part.x), wy = closer(part.y);
            vec2 wide = vec2(0.0), narrow = vec2(0.0);
            float sheer = 0.0;
            vec4 near = vec4(0.0), crisp = vec4(0.0);
            for (int y = -2; y < 4; y++) for (int x = -2; x < 4; x++) {
                vec4 c = texelFetch(uPicture, clamp(first + ivec2(x, y), ivec2(0), size - 1), 0);
                vec2 away = vec2(x, y) - part;
                float w = exp(-dot(away, away) / (2.0 * WIDE * WIDE)), n = exp(-dot(away, away) / (2.0 * NARROW * NARROW));
                wide += w * vec2(c.a, 1.0);
                narrow += n * vec2(c.a, 1.0);
                sheer += w * 4.0 * c.a * (1.0 - c.a);
                vec4 solid = vec4(c.rgb * c.a, c.a);
                near += (n + 1e-4 * w) * solid;
                if (x > -2 && y > -2 && x < 3 && y < 3) crisp += wx[x + 1] * wy[y + 1] * solid;
            }
            float broad = wide.x / wide.y, fine = narrow.x / narrow.y;
            float inside = mix(broad, fine, smoothstep(0.18, 0.27, abs(fine - broad)));
            float edge = (inside - 0.5) / max(length(vec2(dFdx(inside), dFdy(inside))), 0.004);
            float soft = smoothstep(0.10, 0.25, sheer / wide.y);
            float cloth = mix(clamp(edge + 0.5, 0.0, 1.0), clamp(crisp.a, 0.0, 1.0), soft);
            float beside = max(-edge, 0.0) * float(size.x) / float(uSize);
            vec2 place = gl_FragCoord.xy / float(uSize);
            float skin = textureLod(uSkin, place, 0.0).a;
            float seen = 1.0 - smoothstep(0.4, 0.6, textureLod(uUnderCoat, place, 0.0).r) * (1.0 - skin);
            float shadow = SHADOW * exp(-beside / SHADOW_REACH) * (1.0 - soft) * step(0.02, inside) * skin;
            float all = cloth + shadow * (1.0 - cloth);
            vec3 color = mix(near.rgb / max(near.a, 1e-7), crisp.rgb / max(crisp.a, 0.1), smoothstep(0.35, 0.8, crisp.a));
            fColor = vec4(clamp(color, 0.0, 1.0) * cloth / max(all, 1e-5), all * seen);
        }
        """;

    private StainShaders() {
    }
}
