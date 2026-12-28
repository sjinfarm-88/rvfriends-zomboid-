package rvfriends.drivingview;

final class GlassShaders {
    static final String WHOLE_PICTURE = """
        #version 330
        void main() {
            vec2 corner = vec2((gl_VertexID << 1) & 2, gl_VertexID & 2);
            gl_Position = vec4(corner * 2.0 - 1.0, 0.0, 1.0);
        }
        """;

    static final String FACINGS = """
        #version 330
        uniform sampler2D uFarthest;
        uniform mat4 uPictureToScene;
        uniform vec3 uEye;
        uniform vec2 uSize;
        out vec4 fragWall;

        const float NO_WALL = 1.0, OUTSIDE_THE_PICTURE = 3.0;

        vec3 fromEye(ivec2 at, out float depth) {
            if (any(lessThan(at, ivec2(0))) || any(greaterThanEqual(at, ivec2(uSize)))) {
                depth = OUTSIDE_THE_PICTURE;
                return vec3(0.0);
            }
            float turned = texelFetch(uFarthest, at, 0).r;
            depth = turned >= 1.0 ? NO_WALL : 1.0 - turned;
            vec4 scene = uPictureToScene * vec4((vec2(at) + 0.5) / uSize * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
            return scene.xyz / scene.w - uEye;
        }

        vec3 along(ivec2 at, ivec2 step, vec3 here, float depth) {
            float before, after;
            vec3 back = here - fromEye(at - step, before), forth = fromEye(at + step, after) - here;
            return abs(before - depth) < abs(after - depth) ? back : forth;
        }

        void main() {
            ivec2 at = ivec2(gl_FragCoord.xy);
            float depth;
            vec3 here = fromEye(at, depth);
            if (depth == NO_WALL) {
                fragWall = vec4(0.0);
                return;
            }
            vec3 across = cross(along(at, ivec2(1, 0), here, depth), along(at, ivec2(0, 1), here, depth));
            vec3 facing = dot(across, across) > 0.0 ? normalize(across) : -normalize(here);
            fragWall = vec4(dot(facing, here) > 0.0 ? -facing : facing, length(here));
        }
        """;

    static final String GLASS = """
        #version 330
        uniform sampler2D uWalls, uScene;
        uniform mat4 uPictureToScene;
        uniform vec3 uEye, uCorner, uLengths, uSides[3];
        uniform vec2 uSize;
        uniform float uSquare, uLine;
        out float fragGlass;

        const float FACING_YOU = 0.02, SLANTED = 0.44, STEEPNESS = 1.4, LIT = 0.10, RIBS = 0.10;
        const vec3 LIGHT = vec3(0.30, 0.81, 0.50);
        const float RIM = 0.34, RIM_REACH = 0.32, ROUND_RIM = 0.748, BENDS_FROM = 0.45;
        const float LINE = 0.60, HALF_A_LINE = 1.3, LEAST_OF_A_LINE = 0.6, GLOW = 0.2, GLOW_REACH = 6.0, MIDDLE_OF_AN_EDGE = 0.75;
        const float BELOW_THE_HORIZON = 0.6, OVER_THE_ROAD = -0.5, AT_EYE_LEVEL = -0.1;
        const float FADES_FROM = 0.5, FADES_TO = 1.4, SAME_PLACE = 0.06, ON_THE_BOX = 0.15, OFF_THE_BOX = 0.45;
        const float DEPTH_OF_A_RIB = 0.06, DEEPER_THAN_A_RIB = 0.12;
        const float CALMED_OVER = 0.35, MOST_LINES = 160.0, NOWHERE = 1.0e9;
        const int AROUND = 24;

        vec3 fromEye(vec2 at, float depth) {
            vec4 scene = uPictureToScene * vec4(at / uSize * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
            return scene.xyz / scene.w - uEye;
        }

        vec3 wayTo(vec2 at) {
            return normalize(fromEye(at, 1.0));
        }

        float awayFromTheCamera(float distance) {
            return smoothstep(FADES_FROM, FADES_TO, distance);
        }

        float overhead(float height) {
            return smoothstep(OVER_THE_ROAD, AT_EYE_LEVEL, height);
        }

        float onTheBox(float off) {
            return 1.0 - smoothstep(ON_THE_BOX, OFF_THE_BOX, off);
        }

        float least(vec3 of) {
            return min(of.x, min(of.y, of.z));
        }

        float most(vec3 of) {
            return max(of.x, max(of.y, of.z));
        }

        vec3 alongTheBox(vec3 way) {
            return vec3(dot(way, uSides[0]), dot(way, uSides[1]), dot(way, uSides[2]));
        }

        vec4 wall(ivec2 at) {
            return texelFetch(uWalls, clamp(at, ivec2(0), ivec2(uSize) - 1), 0);
        }

        float outOfTheBox(vec3 way, out vec3 through) {
            vec3 from = alongTheBox(-uCorner), step = alongTheBox(way);
            step = mix(step, vec3(1.0e-6), lessThan(abs(step), vec3(1.0e-6)));
            vec3 low = -from / step, high = (uLengths - from) / step, last = max(low, high);
            float leaves = least(last);
            through = vec3(equal(last, vec3(leaves)));
            return leaves > max(most(min(low, high)), 0.0) ? leaves : 0.0;
        }

        float endOfTheBody(ivec2 at) {
            float wall = wall(at).w;
            if (wall == 0.0) return 0.0;
            vec3 way = wayTo(vec2(at) + 0.5), through;
            float leaves = outOfTheBox(way, through);
            float short_ = (leaves - wall) * most(abs(alongTheBox(way)) * through);
            return short_ > 0.0 ? mix(leaves, wall, smoothstep(DEPTH_OF_A_RIB, DEEPER_THAN_A_RIB, short_)) : leaves;
        }

        float endOfTheBodyBeside(ivec2 at) {
            float nearest = 0.0;
            for (int i = 0; i < 8; i++) {
                float turn = 0.7853982 * float(i);
                float other = endOfTheBody(at + ivec2(round(1.5 * GLOW_REACH * uLine * vec2(cos(turn), sin(turn)))));
                if (other > 0.0 && (nearest == 0.0 || other < nearest)) nearest = other;
            }
            return nearest;
        }

        vec3 calmed(ivec2 at, vec4 here) {
            float reach = clamp(CALMED_OVER * uSquare / here.w, 1.0, MOST_LINES * uLine);
            vec3 sum = here.xyz;
            for (int i = 0; i < AROUND; i++) {
                float turn = 2.3999632 * float(i);
                vec2 off = reach * sqrt((float(i) + 0.5) / float(AROUND)) * vec2(cos(turn), sin(turn));
                vec4 other = wall(at + ivec2(round(off)));
                if (other.w > 0.0) sum += other.xyz;
            }
            return normalize(sum);
        }

        float betweenTwoSides(vec3 facing) {
            vec3 side = alongTheBox(facing);
            float strongest = most(abs(side));
            side = vec3(abs(side.x), max(-side.y, 0.0), abs(side.z));
            return smoothstep(BENDS_FROM, 1.0, (side.x + side.y + side.z - most(side) - least(side)) / strongest);
        }

        vec3 nearestSide(vec3 way, float end, out float off, out float rim) {
            vec3 place = alongTheBox(way * end - uCorner), low = abs(place), high = abs(uLengths - place), near = min(low, high);
            off = least(near);
            vec3 on = off == near.x ? vec3(1.0, 0.0, 0.0) : off == near.y ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0);
            bool onTheFloor = on.y == 1.0 && low.y < high.y;
            vec3 rims = exp(-(vec3(near.x, high.y, near.z) + NOWHERE * on) / RIM_REACH);
            rims.y *= overhead(way.y * end + high.y * uSides[1].y);
            rim = onTheFloor ? 0.0 : RIM * most(rims);
            vec3 facing = uSides[0] * on.x + uSides[1] * on.y + uSides[2] * on.z;
            return dot(facing, way) > 0.0 ? -facing : facing;
        }

        float pane(ivec2 at, vec3 way, float end) {
            vec4 here = wall(at);
            float off, straightRim;
            vec3 side = nearestSide(way, end, off, straightRim);
            float flat_ = onTheBox(off);
            vec3 bent = flat_ == 1.0 ? side : calmed(at, here);
            vec3 ribbed = here.w > end + ON_THE_BOX ? side : here.xyz;
            vec3 facing = normalize(mix(normalize(mix(bent, side, flat_)), ribbed, RIBS));
            float slant = 1.0 - abs(dot(facing, way));
            float body = mix(FACING_YOU, SLANTED, pow(slant, STEEPNESS)) * (1.0 + LIT * dot(facing, LIGHT));
            float rim = mix(ROUND_RIM * betweenTwoSides(bent), straightRim, flat_);
            return (body + rim) * awayFromTheCamera(end) * mix(BELOW_THE_HORIZON, 1.0, smoothstep(-0.30, 0.0, way.y));
        }

        float edge(vec3 from, int along, vec3 way, float pixel, float scene, float end) {
            vec3 side = uSides[along];
            float size = uLengths[along], lean = dot(side, way);
            float at = clamp((lean * dot(from, way) - dot(from, side)) / max(1.0 - lean * lean, 1.0e-5), 0.0, size);
            vec3 nearest = from + side * at;
            float ahead = dot(nearest, way), distance = length(nearest);
            if (ahead <= 0.05 || ahead > scene + SAME_PLACE) return 0.0;
            float off = length(nearest - way * ahead) / (ahead * pixel);
            float half_ = max(LEAST_OF_A_LINE, HALF_A_LINE * uLine), reach = GLOW_REACH * uLine;
            float line = max(1.0 - smoothstep(half_ - 0.7, half_ + 0.7, off), GLOW * exp(-off * off / (reach * reach)));
            float part = mix(1.0, MIDDLE_OF_AN_EDGE, smoothstep(0.0, 0.5, min(at, size - at) / size));
            float clear = along == 1 ? 1.0 : overhead(nearest.y);
            return LINE * line * part * clear * onTheBox(abs(distance - end)) * awayFromTheCamera(distance);
        }

        float edges(vec3 way, float pixel, float scene, float end) {
            vec3 across = uSides[0] * uLengths[0], roof = uCorner + uSides[1] * uLengths[1], along = uSides[2] * uLengths[2];
            float strongest = 0.0;
            for (int i = 0; i < 2; i++) {
                float other = float(i);
                strongest = max(strongest, edge(roof + along * other, 0, way, pixel, scene, end));
                strongest = max(strongest, edge(roof + across * other, 2, way, pixel, scene, end));
                strongest = max(strongest, edge(uCorner + across * other, 1, way, pixel, scene, end));
                strongest = max(strongest, edge(uCorner + across * other + along, 1, way, pixel, scene, end));
            }
            return strongest;
        }

        void main() {
            ivec2 at = ivec2(gl_FragCoord.xy);
            vec3 way = wayTo(gl_FragCoord.xy);
            float depth = textureLod(uScene, gl_FragCoord.xy / uSize, 0.0).r;
            float scene = depth >= 1.0 ? NOWHERE : length(fromEye(gl_FragCoord.xy, depth));
            float end = endOfTheBody(at);
            float glass = end > 0.0 && end < scene + SAME_PLACE ? pane(at, way, end) : 0.0;
            if (end == 0.0) end = endOfTheBodyBeside(at);
            float lines = end > 0.0 ? edges(way, length(wayTo(gl_FragCoord.xy + vec2(1.0, 0.0)) - way), scene, end) : 0.0;
            fragGlass = glass + lines - glass * lines;
        }
        """;

    static final String LAY_OVER = """
        #version 330
        uniform sampler2D uGlass;
        uniform vec4 uPlace;
        uniform float uStrength;
        uniform vec3 uPanini;
        uniform vec2 uPaniniTan;
        out vec4 fragColour;

        vec2 straightened(vec2 at) {
            float distance = uPanini.x;
            if (distance <= 0.0) return at;
            vec2 bent = (at * 2.0 - 1.0) * uPanini.yz;
            float k = bent.x * bent.x / ((distance + 1.0) * (distance + 1.0));
            float cosine = (sqrt(1.0 + k * (1.0 - distance * distance)) - k * distance) / (1.0 + k);
            return bent * (distance + cosine) / ((distance + 1.0) * cosine) / uPaniniTan * 0.5 + 0.5;
        }

        void main() {
            float glass = textureLod(uGlass, straightened((gl_FragCoord.xy - uPlace.xy) / uPlace.zw), 0.0).r;
            fragColour = vec4(vec3(glass * uStrength), 0.0);
        }
        """;

    private GlassShaders() {}
}
