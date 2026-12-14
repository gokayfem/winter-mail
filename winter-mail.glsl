#version 300 es
// WINTER MAIL
// One source and one entry point. The host defines VERTEX for vertex work
// and one of SHADOW, SURFACE, GLAZE, SKY, VOLUME, SNOW, LENS, BLUR, GRADE.
// X runs along the track, Y is height over rail and Z faces the valley camera.
// Intermediate targets are top down. The grade flips them for display.
precision highp float;
precision highp int;
precision highp sampler2D;
precision highp sampler3D;
precision highp sampler2DShadow;
const float PI = 3.14159265359;
layout(std140) uniform Shot {
    vec4 image, eye, rx, uy, fw, train, lighting, sr, su, sf, focus;
    vec4 poses[40], nextCam, nextRx, nextUy, nextFw, nextPoses[40];
} u;
#define saturate(x) clamp((x),0.0,1.0)
#define max3(a,b,c) max(max(a,b),c)
#define min3(a,b,c) min(min(a,b),c)
float copysign(float a,float b){return b<0.?-abs(a):abs(a);}
vec4 clipSpace(vec4 p){return vec4(p.x,-p.y,2.*p.z-p.w,p.w);}
#ifdef VERTEX
#define FLOW out
#else
#define FLOW in
#if !defined(SHADOW)
layout(location=0) out vec4 result;
#endif
#endif
#if defined(SHADOW) || defined(SURFACE) || defined(GLAZE)
#ifdef VERTEX
layout(location=0) in vec3 point;
layout(location=1) in vec3 normal;
layout(location=2) in vec2 typeAndPart;
layout(location=3) in float patina;
#endif
#ifndef SHADOW
struct Vary {vec3 p, local, n;float tint, m, bone;};
FLOW vec3 worldPoint, objectPoint, worldNormal;
FLOW float colorScale;
flat FLOW vec2 surfaceCode;
#endif
#elif defined(SNOW)
FLOW vec3 footprint;
FLOW vec4 illumination;
#else
FLOW vec2 screen;
#endif
#if defined(SKY) || defined(SURFACE) || defined(GLAZE) || defined(VOLUME)
uniform sampler3D tex;
#endif
#if defined(SURFACE)
uniform sampler2DShadow depth;
uniform sampler2D woodAO;
FLOW vec3 shutterEnd;
#ifndef VERTEX
layout(location=1) out vec2 motion;
#endif
#elif defined(VOLUME)
uniform sampler2D world;
uniform sampler3D fineGas, coarseGas;
#ifndef VERTEX
layout(location=1) out float focusHint;
#endif
#elif defined(LENS)
uniform sampler2D scene, volume, depthHint, velocity;
#elif defined(BLUR)
uniform sampler2D t;
#elif defined(GRADE)
uniform sampler2D base,t1,t2,t3,t4,t5,t6;
#endif
float hash(vec2 p) {
    vec3 q = fract(p.xyx * vec3(.1031, .1030, .0973));
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}
float sq(float a) {
    return a * a;
}
float sq(vec2 v) {
    return dot(v, v);
}
float sq(vec3 v) {
    return dot(v, v);
}
float bell(float x) {
    return exp(-x * x);
}
vec3 spin(vec3 p, float a) {
    float c = cos(a), s = sin(a);
    return vec3(c * p.x - s * p.y, s * p.x + c * p.y, p.z);
}
vec4 project(vec3 p) {
    vec3 v = p - u.eye.xyz;
    float z = dot(v, u.fw.xyz);
    return vec4((dot(v, u.rx.xyz) * u.eye.w + u.uy.w * z) * u.rx.w,
                  dot(v, u.uy.xyz) * u.eye.w + u.fw.w * z, z - .125, z);
}
vec3 ray(vec2 uv) {
    vec2 q = uv * vec2(2.0, -2.0) + vec2(-1.0, 1.0);
    q.x /= u.rx.w;
    return normalize((q.x - u.uy.w) * u.rx.xyz + (q.y - u.fw.w) * u.uy.xyz + u.eye.w * u.fw.xyz);
}
vec3 lightspace(vec3 p) {
    return vec3(dot(u.sr, vec4(p, 1.0)), dot(u.su, vec4(p, 1.0)), dot(u.sf, vec4(p, 1.0)));
}
vec3 sprung(vec3 p, float part) {
    if (part != 1.0 || p.y < 1.214) return p;
    float height = smoothstep(1.214, 1.751, p.y);
    float x = p.x - u.train.x;
    float center =
        x > -7.926 ? 0. : (x > -14.83 ? -11.23 : -23.72 + round((x + 23.72) / 17.64) * 17.64);
    float road = u.train.x + center;
    float az = 2.0 * u.poses[2].w + .7;
    float impulse = .0024 * sin(az) + .00093 * sin(2.0 * az);
    float roll = .0038 * sin(road * .734) + .0012 * sin(road * 1.69);
    float bounce = .0047 * sin(road * 1.176) + .0022 * cos(road * 2.847) + .0066 * sin(road * .44);
    float off = height * (bounce + (center == 0.0 ? impulse : 0.0) - roll * p.z);
    p.z += height * roll * (p.y - 1.16);
    p.y += off;
    return p;
}
float lampBeam(vec3 p) {
    vec3 d = p - vec3(3.933, 3.647, 0.0);
    float r = max(.33, .318 + d.x * .137);
    float w = sq(d.y + d.x * .041) + sq(d.z);
    return exp(-1.51 * w / sq(r)) * (1.0 - smoothstep(27., 53., d.x)) * smoothstep(-.3, .066, d.x) /
           (1.0 + max(d.x, 0.) * .122);
}
const vec3 copper = vec3(1.0, .42, .12);
const vec3 celeste = vec3(.389, .628, .983);
#if !defined(VERTEX) && (defined(SKY) || defined(SURFACE) || defined(GLAZE) || defined(VOLUME))
float noise(sampler3D tex, vec3 p) {
    return texture(tex, (p + .5) / 96.).r;
}
vec3 nv(sampler3D tex, vec3 p) {
    return texture(tex, (p + .5) / 96.).rgb;
}
float fb(sampler3D tex, vec3 p) {
    float v = noise(tex, p) * .50;
    p = p.yzx * 2.06 + 10.24;
    v += noise(tex, p) * .266;
    p = p.zxy * 2.03;
    v += noise(tex, p) * .134;
    return v + .10 * noise(tex, p * 2.09);
}
vec3 horizon(vec3 d) {
    float h = exp(-sq((d.y - .043) * 7.26));
    float light = smoothstep(-.88, .95, d.x);
    return mix(vec3(.031, .084, .196),
               mix(vec3(.242, .369, .545), vec3(.839, .405, .198), light), h);
}
#endif
#if !defined(VERTEX) && defined(SURFACE)
const float Iron = 0.0;
const float Blue = 1.0;
const float Steel = 2.0;
const float Silver = 3.0;
const float Red = 4.0;
const float Gold = 5.0;
const float Coal = 6.0;
const float Brass = 7.0;
const float Tire = 8.0;
const float Green = 9.0;
const float Wood = 10.0;
const float Black = 11.0;
const float Glass = 12.0;
const float Lit = 13.0;
const float Headlamp = 14.0;
const float Port = 15.0;
const float Snow = 16.0;
const float Stone = 17.0;
const float Darkstone = 18.0;
const float Track = 19.0;
const float Gravel = 20.0;
const float Fir = 21.0;
const float Bark = 22.0;
const float Rock = 23.0;
const float Velvet = 24.0;
const float Dim = 25.0;
const float Polished = 26.0;
const float White = 27.0;
const float Light = 28.0;
const float Maroon = 29.0;
const float Redlamp = 30.0;
const float Forging = 31.0;
const float Bearing = 32.0;
const float Sash = 33.0;
const float CarWall = 34.0;
const float Mohair = 35.0;
const float Linen = 36.0;
const float Lantern = 37.0;
const float Rack = 38.0;
const float Cord = 39.0;
const float CutGlass = 40.0;
const float Tread = 41.0;
const float Pilot = 42.0;
const float Buffer = 43.0;
const float Lagging = 44.0;
const float Curtain = 45.0;
const float Shade = 46.0;
vec3 air(vec3 col, vec3 p, vec3 d, float dist, sampler3D tex, float time) {
    float val = 0.0;
    if (dist > 38.0) {
        float cloud = fb(tex, vec3(.016, .047, .016) * p);
        float bank = fb(tex, (p + vec3(1.61 * time, 0.0, -.27 * time)) * vec3(.0092, .061, .0087));
        val = .774 * bell((p.y + 53.0) * .038) * smoothstep(99., 290., dist) *
              smoothstep(.317, .691, bank);
        val += dist * .00378 * (.23 + 1.46 * cloud) * smoothstep(93., 346., dist) *
               exp(-.019 * max(-39., p.y + 26.));
        val += .819 * smoothstep(86., 391., dist) * bell((p.y + 42.0) * .036);
    }
    vec3 mist = mix(vec3(.038, .073, .127), vec3(.161, .269, .401), saturate(.43 + d.y * 1.89));
    vec3 h = horizon(d);
    float far = smoothstep(320., 3370., dist);
    vec3 fog = mix(mist, h, far * .397);
    if (dist > 205.0) {
        vec3 mid = p - d * max(0., dist - 324.0);
        float stratus = fb(tex, (mid + vec3(time, 0.0, 0.0)) * vec3(.026, .068, .014) +
                                    .531 * nv(tex, mid * .022));
        fog += vec3(.041, .068, .097) * smoothstep(.368, .734, stratus) *
               bell((mid.y + 43.0) * .029) * smoothstep(205., 459., dist);
    }
    float optical = dist * .00063 * (1.0 - .677 * smoothstep(270., 2251., dist)) + val;
    return mix(fog, col, exp(-optical));
}
// A second wall and a row of compartments are seen through the damp glass.
// Offsetting the view ray at several distances gives the lamps and seats parallax.
vec3 compartment(vec3 p, vec3 d, vec3 r, vec3 env, float tint, float material,
                   sampler3D tex, float time) {
    float inside = max(.139, abs(d.z));
    float coating = fb(tex, p * vec3(18.0, 6.0, 29.0));
    vec2 near = p.xy + .113 * d.xy / inside;
    vec2 middle = p.xy + .547 * d.xy / inside;
    vec2 wall = p.xy + 1.936 * d.xy / inside;
    vec2 w = wall - vec2(0.0, 2.73);
    float cell = floor((w.x + .36) / 2.636);
    float id = hash(vec2(cell, 5.937));
    float a = fract((w.x + .36) / 2.636) - .5;
    float frame = .5 - abs(a);
    float height = bell((wall.y - 3.186) * 2.481);
    float field = fb(tex, vec3(wall.x * 1.67, wall.y * 3.0, p.z));
    vec3 amber =
        mix(vec3(2.23, .754, .127), vec3(2.52, 1.31, .378), smoothstep(.161, .869, id));
    vec3 c = mix(vec3(.142, .041, .013), amber, .253 + .411 * height + .314 * field);
    vec3 panelling = vec3(.182, .052, .023);
    c *= .39 + .61 * smoothstep(.025, .091, frame);
    c *= 1.0 - .56 * bell((wall.y - 3.276) / .044);
    float lamp = length((middle - vec2(0.0, 3.102)) * vec2(.56, 1.0) -
                        vec2(middle.x * .56 - fract(middle.x / 2.636 + .371) + .5, 0.0));
    c += vec3(4.31, 2.36, .64) * (1.0 - smoothstep(.034, .079, lamp)) * .76 +
         amber * 1.342 * exp(-sq(lamp * 6.8));
    c *= .637 + .603 * id;
    float back = abs(fract((middle.x - .573) / 1.318) - .5);
    float seat = smoothstep(.287, .401, back) *
                 (1.0 - smoothstep(2.508, 2.667, middle.y + .72 * sq(1.0 - 2.0 * back)));
    c = mix(c, panelling, .859 * seat);
    c = mix(c, vec3(1.274, .382, .073), .254);
    if (p.x > -8.0) {
        float glow =
            .46 + .11 * sin(time * 8.9) + .067 * sin(17.51 * time) + .04 * cos(time * 22.139);
        c = amber * (.289 + .528 * bell((p.y - 3.17) * 2.62) + glow * bell((near.x + 5.432) / .256));
        c *= .481 + .52 * smoothstep(.114, .186, abs(middle.x + 6.214));
        c += amber * (.18 + .097 * cos(47.0 * middle.x)) * bell((p.y - 3.49) / .094);
        c *= 1.0 - .461 * bell((near.x + 6.592) / .071);
        c += vec3(2.883, 1.199, .23) * bell((middle.x + 5.932) / .066) *
             bell((middle.y - 3.394) / .087);
    }
    if (p.x > -4.757) {
        vec2 port = p.yz + .239 * d.yz / max(.3, abs(d.x));
        float a = (port.y - copysign(1.028, p.z));
        c *= .93 - .817 * bell((a + .096) * 29.0) - .21 * bell((a - .037) * 87.0);
        c *= .796 + .248 * smoothstep(.008, .266, port.x - 3.241);
    }
    if (material == Light) {
        float crease = sin(133.471 * p.x + 2.81 * sin(p.y * 4.639));
        c = vec3(.587, .137, .023) * (.94 + .289 * crease + .401 * coating);
    }
    c *= (.741 + .413 * coating) * tint * (material == Dim ? .179 : 1.);
    float sky = fb(tex, (p + r * 31.0) * vec3(.34, .061, .18));
    vec3 mirrored = mix(vec3(.003, .009, .017), vec3(.094, .202, .366),
                          smoothstep(.392, .581, sky + .448 * r.y));
    float streaks = fb(tex, p * vec3(132.0, 3.0, 111.0));
    float reflection = .091 + .49 * pow(1.0 - inside, 1.43) + .139 * coating;
    float mist = bell((p.y - 2.343) * 6.143) + .449 * bell((p.y - 3.238) * 7.13);
    float frost = .41 * smoothstep(.36, .824, coating + .104 * streaks) * mist;
    c = mix(c, mirrored + env * .329, reflection * (.726 + .554 * streaks));
    return mix(c, c * .627 + vec3(.119, .142, .191), frost);
}
vec3 upholstery(vec3 l, vec3 n, vec3 d, float m, float tint, sampler3D tex) {
    if (l.x > -8.0) {
        vec3 toLight = vec3(-6.367, 3.512, -.113) - l;
        float energy = 1.0 / (.48 + sq(toLight));
        float pattern = fb(tex, l * vec3(19.0, 2.37, 18.0));
        if (m == Lantern) return vec3(3.86, 1.744, .45);
        vec3 amber = vec3(1.93, .746, .162);
        if (m == CarWall)
            return amber * (.76 + energy) * (.517 + .661 * pattern) * (.691 + .257 * n.x);
        if (m == Linen) return amber * (.399 + .36 * energy);
        float k = pow(saturate(dot(normalize(toLight), reflect(d, n))), 6.);
        return amber * (.048 + .092 * energy + .461 * k);
    }
    float car = round((l.x + 23.72) / 17.64);
    float x = l.x + 23.72 - car * 17.64;
    float cell = round(x / 1.318);
    float center = cell * 1.318;
    float id = hash(vec2(cell + 13.73, car + 1.27));
    vec3 offset = vec3(x - center, l.y - 2.774, l.z - .795);
    float falloff = 1.0 / (.121 + sq(offset));
    vec3 lit = mix(vec3(1.37, .559, .173), vec3(1.37, .838, .469), id);
    float grain = fb(tex, l * vec3(7.0, 45.0, 31.0));
    float wash = .358 + .451 * bell((l.y - 3.188) * 6.93) + .217 * max(-n.y, 0.);
    float spill = .266 + .49 * dot(n, -normalize(offset));
    vec3 incident = lit * (wash + falloff * (.109 + .294 * max(.071, spill)));
    if (m == Lantern) {
        if (tint < .095) return vec3(.048, .033, .026);
        float pleats = .912 + .088 * cos(atan(offset.x, offset.z) * 18.0);
        return lit * tint * pleats * (1.892 + 1.69 * bell((offset.y + .09) * 18.0));
    }
    vec3 base = vec3(.538, .42, .234);
    if (m == Mohair) base = vec3(.063, .027, .019) * (.54 + .921 * grain);
    if (m == Linen) base = vec3(.838, .732, .558) * (.638 + .57 * grain);
    if (m == Cord)
        base = vec3(.052, .089, .094) * (.617 + .652 * grain) +
               vec3(.31, .208, .071) * smoothstep(.41, .49, abs(fract(l.z * 13.85) - .5));
    if (m == Rack) base = vec3(.164, .076, .018);
    if (m == Curtain) base = vec3(.326, .198, .096) * (.59 + .591 * n.x + .46 * grain);
    if (m == Shade) base = vec3(.602, .482, .34) * (.69 + .437 * grain);
    vec3 c = base * incident * tint;
    c += vec3(.018, .023, .031) * (.29 + .547 * grain) * max(0., n.z);
    if (m == Rack)
        c += lit * .481 * tint * pow(saturate(dot(-normalize(offset), reflect(d, n))), 17.);
    return c;
}
#endif
#if defined(VERTEX) && defined(SNOW)
float randv(uint i) {
    i = (i ^ (i >> 16)) * 0x7feb352du;
    i = (i ^ (i >> 15)) * 0x846ca68bu;
    return float(i ^ (i >> 16)) * (1. / 4294967296.);
}
#endif
#if !defined(VERTEX) && defined(GRADE)
vec3 filmic(vec3 x) {
    return saturate((x * (2.51 * x + .03)) / (x * (2.43 * x + .59) + .14));
}
#endif
#if !defined(VERTEX) && defined(VOLUME)
vec2 boxInterval(vec3 p, vec3 d, vec3 lo, vec3 hi, float bound) {
    vec3 a = (lo - p) / d, b = (hi - p) / d;
    return vec2(max(max3(min(a, b).x, min(a, b).y, min(a, b).z), .041),
                  min(min3(max(a, b).x, max(a, b).y, max(a, b).z), bound));
}
vec2 exhaust(vec3 p, float time, sampler3D tex) {
    float x = max(0., 2.47 - p.x);
    // Travel in the established wake. Pulse spacing is the
    // distance travelled between the four exhaust events per revolution.
    float age = x / 10.813 + .052 * (1.0 - exp(-x * 2.93));
    float phase = time - age;
    float beat = .5 + .5 * cos(4.0 * (phase * 9.633 / .82 - .931) - .492);
    float tight = exp(-.389 * x);
    float radius = .267 + .894 * sqrt(x * .569) + .038 * x;
    radius *= 1.0 + .256 * (beat - .5) * tight + .107 * sin(phase * 7.43) * smoothstep(.6, 6., x);
    float y = 4.494 + 1.517 * sqrt(x) + .023 * x + .248 * sin(phase * 4.143) * min(x * .547, 3.);
    y += .173 * (beat - .46) * tight * min(1., x * 3.76);
    float off = .479 * age + .171 * sin(2.417 * phase) * min(3., age);
    vec2 yz = p.yz - vec2(y, off);
    if (sq(yz) > sq(1.84 * radius)) return vec2(0);
    vec3 k = vec3(phase * 3.916, p.y * .47 - time * .691, p.z * .484 - time * .247);
    k += vec3(.172 * yz.x, -.064 * yz.y, .08 * yz.x) * tight;
    vec3 rotor = nv(tex, k * 1.42 + vec3(0.0, phase * .519, time * .328)) - .5;
    float swirl = fb(tex, vec3(phase * 12.2, (p.y - time * 2.87) * 1.26, p.z * 1.844));
    vec3 curl = nv(tex, k * .571) - .5;
    float f = fb(tex, k + curl * 2.383 + rotor * .652);
    float detail = noise(tex, k * 6.672);

    yz += radius * (curl.xy * 1.122 + rotor.zy * .371) * smoothstep(0., 1., x);
    float g = 1.0 - length(yz) / radius + (swirl - .5) * (.553 + .431 * tight);
    float density = smoothstep(.013, .781,
                               g + 1.937 * (f - .5) + .094 * (detail - .51) +
                                   .412 * (beat - .5) * exp(-age * 2.76));
    density *= (1.0 - smoothstep(2.562, 2.863, p.x)) * smoothstep(4.24, 4.478, p.y);
    density *= 2.31 * (.81 + .329 * beat * tight + .134 * f) * exp(-age * .387) *
               (1.0 - smoothstep(74., 109., x));
    float lum = saturate(.506 + .51 * yz.x / radius - .29 * yz.y / radius + .638 * (f - .5) +
                         .24 * (detail - .5) + .386 * (swirl - .5));
    float soot = smoothstep(.366, .761, swirl + .111 * rotor.x + .139 * (1.0 - beat) * tight);
    lum *= 1.0 - .402 * soot * tight;
    lum += .146 * rotor.z + .127 * (beat - .46) * tight;
    return vec2(density, saturate(lum));
}
// Flow within the first metres. The moving lip lies at local (0.0,0.0,0.0).
// Optical density is carried by the simulated gas. Mixing air into the jet
// condenses a paler steam mantle around the hotter soot-bearing core.

// The simulation carries only concentration. The two grids are measured
// from the lip of the sprung stack. Blend across their shared volume.
float gas(vec3 p) {
    vec3 fineUV=(p-vec3(-2.112,-.288,-.96))/vec3(3.072,2.688,1.92);
    vec3 coarseUV=(p-vec3(-6.24,-.288,-2.112))/vec3(7.296,6.528,4.224);
    vec3 edge=min(fineUV,1.-fineUV);
    float blend=smoothstep(.026,.113,min3(edge.x,edge.y,edge.z));
    return mix(texture(coarseGas,coarseUV).r,texture(fineGas,fineUV).r,blend);
}
vec3 ventProperties(vec3 p, float t,
                      sampler3D field) {
    if (p.y < -.068 || p.y > 6.187 || abs(p.z) > 2.09 || p.x > 1.034 || p.x < -6.204) return vec3(0);
    float radial = length(p.xz);
    float fade = smoothstep(-.069, .008, p.y) * (1.0 - smoothstep(1.78, 2.084, abs(p.z))) *
                 (1.0 - smoothstep(5.76, 6.17, p.y)) * (1.0 - smoothstep(.76, 1.03, p.x));
    if (p.y < .016 && radial > .304) return vec3(0);
    float density = gas(p);
    if (density < .001 && (radial > .736 || p.y > 1.76)) return vec3(0);
    float w = length(p);
    float expansion = smoothstep(.049, 1.613, w);
    // Subvoxel filamentation follows the source near the rim and the
    // relative wind in the free plume. Fluid motion dominates the shape.
    vec3 sweep = p + vec3(10.813 * t, -2.184 * t, -.479 * t);
    vec3 rise = vec3(p.x + 2.17 * t, p.y - 13.97 * t, p.z);
    float lift = smoothstep(.428, 2.317, w);
    vec3 swirl = mix(nv(field, rise * 3.85), nv(field, sweep * 2.419), lift) - .5;
    vec3 wave =
        mix(nv(field, rise * 7.86 + 2.17 * swirl), nv(field, sweep * 5.407 + 2.37 * swirl), lift) -
        .5;
    float shear = smoothstep(.013, .448, p.y) * (1.0 - smoothstep(.693, 1.727, p.y));
    // The large shear eddies along the outside of the column travel
    // more slowly than the hot core as they entrain the passing air.
    vec3 shearRoll = nv(field, (p + vec3(t * 4.196, -t * 6.531, 0.0)) * 3.37 + swirl * .751) - .5;
    float rim = shear * (1.0 - smoothstep(.019, .646, density));
    vec3 pos =
        p + shearRoll * .197 * rim +
        swirl * (.026 + .143 * smoothstep(.007, .57, p.y) + .084 * expansion + .172 * shear) +
        wave * (.012 + .076 * smoothstep(.007, .47, p.y) + .027 * shear);
    float exposed = gas(pos);
    if (exposed + density < .001) return vec3(0);
    float streak =
        mix(noise(field, rise * 11.2 + wave * 2.74), noise(field, sweep * 8.2 + swirl * 2.417), lift);
    density = mix(density, exposed, .772 + .141 * shear) * fade * (.756 + .488 * streak);
    float lean = smoothstep(.04, .718, 1.0 - density);
    float cooling = smoothstep(.047, 1.29, p.y + .353 * swirl.y + .176 * wave.y + .209 * shearRoll.z);
    float white = mix(.042, 1., saturate(.312 * expansion + .688 * cooling)) * (.12 + .88 * lean);
    // The core carries carbon particles and absorbs more of the sky.
    // A thin, turbulent wet rim condenses first, catching the low light.
    float jacket = smoothstep(.512, .917, 1.0 - density) * smoothstep(-.023, .347, p.y);
    white = mix(white, 1., (.244 + .164 * shearRoll.x) * jacket);
    float extinction = density * (5.52 + white * 2.91);
    vec3 sun = normalize(vec3(.871, 1.0, -.528));
    float s = .056 + .111 * expansion;
    float tau = 0.0;
    float distance = s * .581;
    for (float i = 0.0; i < 7.0; i++) {
        vec3 hit = mix(pos, p, .273) + sun * distance;
        float column = gas(hit);
        tau += s * column * (5.93 + white * 2.29);
        distance += s;
        s *= 1.43;
    }
    float ceiling = gas(p + vec3(.01, .376, .081)) * .473 +
                    gas(p + vec3(.01, .91, .105)) * .69;
    float sky = exp(-ceiling * 4.39);
    float light = exp(-tau * 1.087);
    return vec3(extinction, (.111 + .237 * sky + .667 * light) * (.924 + .076 * white), white);
}
#endif

// All passes share the time, lens, mechanical poses and material space.
void main() {
#ifdef VERTEX
    #if defined(SHADOW) || defined(SURFACE) || defined(GLAZE)
    vec4 pose=u.poses[int(typeAndPart.y)];
    vec3 position=sprung(spin(point,pose.w)+pose.xyz,typeAndPart.y);
    #ifdef SHADOW
    gl_Position=clipSpace(vec4(lightspace(position),1.));
    #else
    gl_Position=clipSpace(project(position));
    worldPoint=position;
    objectPoint=point;
    worldNormal=spin(normal,pose.w);
    colorScale=patina/4096.;
    surfaceCode=typeAndPart;
    #ifdef SURFACE
    // Project every joint a second time, at the end of its shutter interval.
    vec4 endPose=u.nextPoses[int(typeAndPart.y)];
    vec3 onward=sprung(spin(point,endPose.w)+endPose.xyz,typeAndPart.y)-u.nextCam.xyz;
    shutterEnd=vec3(dot(u.nextRx.xyz,onward)*u.nextRx.w*u.nextCam.w,
                   -dot(u.nextUy.xyz,onward)*u.nextCam.w,dot(u.nextFw.xyz,onward));
    #endif
    #endif
    #elif defined(SNOW)
    float id=float(gl_VertexID), ix=float(gl_InstanceID);
    vec2 uv =
        vec2(id == 1.0 || id == 2.0 || id == 4.0 ? 1.0 : -1.0, id == 0.0 || id == 1.0 || id == 3.0 ? -1.0 : 1.0);
    vec3 v = vec3(randv(uint(ix + 54.0)), randv(uint(ix + 8332.0)), randv(uint(ix + 813213.0)));
    float t = u.image.z;
    float size = randv(uint(ix + 67214.0));
    float span = ix < 13732.0 ? 23.7 : 63.;
    vec3 pos =
        v * span + vec3(-1.692 * t + .87 * sin(1.578 * t + v.z * 231.0), -t * (1.554 + v.y * .931),
                          t * .534 + .37 * sin(1.161 * t + v.x * 677.0));
    vec3 p = (fract((pos - u.eye.xyz) / span + .5) - .5) * span;
    float dist = length(p);
    float scale = dist * 2. / (u.image.y * u.eye.w);
    float r = (.0037 + .0087 * sq(size)) * (span / 23.7);
    bool spindrift = ix >= 26346.0;
    float life = 1.0;
    vec3 kick = vec3(0.0);
    if (spindrift) {
        float span = .291 + .168 * v.x;
        float f = fract(t / span + v.z * 57.269);
        float age = f * span;
        float side = mod(ix,2.)>0. ? 1.0 : -1.0;
        float source = 1.69 - 1.79 * floor(v.x * 4.0);
        float speed = 5.97 + 3.21 * v.z;
        float rise = .718 + 1.214 * v.y;
        float drift = .184 + 1.43 * size;
        p = vec3(u.train.x + source - speed * age, .006 + rise * age - 4.905 * age * age,
                   side * (.89 + drift * age)) -
            u.eye.xyz;
        kick = vec3(u.train.y - speed, rise - 9.81 * age, side * drift);
        life = smoothstep(0., .16, f) * (1.0 - smoothstep(.59, .95, f)) *
               smoothstep(-.014, .024, p.y + u.eye.y);
        dist = length(p);
        scale = dist * 2. / (u.image.y * u.eye.w);
        r = .0011 + .0041 * sq(size);
    }
    float glow = lampBeam(p + u.eye.xyz - vec3(u.train.x, 0.0, 0.0));
    float radius = max(r, scale * 1.31) +
                   (.0043 * dist) * min(.95, abs(1.0 - u.focus.x / max(dist, .201))) * .507;
    float alpha = (u.focus.w >= 228.0 && u.focus.w < 348.0 ? .661 : 1.) *
                  saturate(1.169 * sq(r / radius)) *
                  (1.0 - smoothstep(.362 * span, .498 * span, dist)) * smoothstep(.47, 1.75, dist) *
                  (.583 + .339 * v.x);
    if (spindrift)
        alpha = life * .412 * saturate(1.26 * sq(r / radius)) * (1.0 - smoothstep(12., 33., dist));
    else
        alpha *= u.focus.w >= 546.0 ? .47 : .921;
    // Limit the light gathered by the far-field flakes as they pass the lens.
    alpha *= mix(.112, 1., smoothstep(.613, 3.67, dist));
    float resolved = 1.0 - smoothstep(.008, .041, r * u.eye.w / max(.12, dist));
    vec3 c = vec3(.481, .651, .846) + vec3(25.14, 12.302, 4.31) * glow * (.15 + .85 * resolved);
    // Integrate the path swept by each flake between shutter samples.
    vec3 velocity = vec3(-1.692 + 1.373 * cos(1.578 * t + v.z * 231.0), -1.554 - v.y * .931,
                             .534 + .429 * cos(1.161 * t + v.x * 677.0));
    if (spindrift) velocity = kick;
    vec3 p1 = u.eye.xyz + p + velocity * u.nextFw.w - u.nextCam.xyz;
    float z0 = dot(p, u.fw.xyz), z1 = dot(p1, u.nextFw.xyz);
    vec2 delta = vec2(dot(p1, u.nextRx.xyz), dot(p1, u.nextUy.xyz)) * u.nextCam.w / u.eye.w * z0 /
                       max(.074, z1) -
                   vec2(dot(p, u.rx.xyz), dot(p, u.uy.xyz));
    float stretch = min(48., .5 * length(delta) / radius);
    vec2 tang = normalize(delta + vec2(1.e-6, 0.));
    vec2 st = uv * vec2(1.0 + stretch, 1.0);
    vec2 offset = st.x * tang + st.y * tang.yx * vec2(-1.0, 1.0);
    vec3 center = u.eye.xyz + p + (u.rx.xyz * offset.x + u.uy.xyz * offset.y) * radius;

    gl_Position=clipSpace(project(center));
    footprint=vec3(st,stretch);
    illumination=vec4(c,alpha);
    #else
    screen=vec2(gl_VertexID==2?2.:0.,gl_VertexID==1?2.:0.);
    gl_Position=vec4(2.*screen-1.,1.,1.);
    #endif
#else
    #if defined(SURFACE) || defined(GLAZE)
    Vary v=Vary(worldPoint,objectPoint,worldNormal,colorScale,surfaceCode.x,surfaceCode.y);
    #endif
    #if defined(SURFACE)
    // Glacier, masonry, pine, ground, patinated metal and carriage interiors.
    vec3 p = v.p, L = v.local, n = normalize(v.n), d = p - u.eye.xyz;
    float dist = length(d);
    d /= dist;
    float m = v.m;
    bool wheel = (v.bone >= 2.0 && v.bone <= 4.0) || (v.bone >= 8.0 && v.bone <= 10.0);
    bool link = v.bone == 5.0 || v.bone == 6.0 || v.bone == 11.0 || v.bone == 12.0;
    bool chassis = v.bone == 1.0;

    vec3 q = p - vec3(u.train.x, 0.0, 0.0);
    float size = dist * 2.0 / (u.image.y * u.eye.w);
    vec3 c = vec3(0.0);
    float z = dot(p - u.eye.xyz, u.fw.xyz);
    if ((m >= CarWall && m <= Cord) || m == Curtain || m == Shade) {
        c = upholstery(L, n, d, m, v.tint, tex);
    } else if (m == Rock) {
        vec3 o = p * vec3(.043, .028, .036);
        vec3 band = nv(tex, o * .69);
        vec3 crag = nv(tex, o) + nv(tex, o * 2.9) * .598 + nv(tex, o * 7.22) * .391;
        vec3 layer = p * vec3(.017, .151, .036);
        layer.y += 1.58 * band.z - .026 * p.x;
        float stratum = fb(tex, layer);
        float f = fb(tex, o * 4.51);
        float cliff = saturate(1.143 - n.y);
        n = normalize(n + (crag - 1.0) * (.338 + cliff * .264) +
                      cliff * vec3(.119, .713, .194) * (stratum - .54));
        float sun = saturate(dot(n, normalize(vec3(1.0, .271, .109))));
        float crevice =
            saturate(.176 + v.tint * .741 + .31 * n.y + .154 * n.z + .175 * (stratum - .44));
        float chute = fb(tex, p * vec3(.143, .014, .141) + band * 1.4);
        float snow = smoothstep(
            .213, .481, n.y * .786 + .286 * f - .17 * crag.y + .24 * v.tint + .273 * (chute - .47));
        vec3 ash = mix(vec3(.016, .023, .041), vec3(.094, .113, .144), stratum);
        vec3 basin = mix(vec3(.065, .121, .246), vec3(.176, .303, .486), saturate(n.y));
        c = mix(ash, basin, snow) * (.692 + .61 * f);
        float high = p.y / max(280., length(p.xz));
        float pink = smoothstep(.119, .186, high + .032 * (f - .58) + .061 * (band.r - .41));
        float wall = smoothstep(.142, .524, .672 * sun + .346 * band.g - .091 * chute);
        c += mix(vec3(.173, .091, .052), vec3(1.53, .631, .273), snow) * sun * pink * wall;
        c *= crevice;
        if (dist < 392.0) c *= .68 + .242 * stratum;
    } else if (m == Fir || m == Bark || m == Snow) {
        float r = fb(tex, (abs(p.z) < 1.56 && p.y > 1.239 ? L : p) * .812);
        float a = saturate(n.y * .67 + .45 * n.x - .35 * n.z);
        float k = max(.062, n.y * .37 + .459 + .34 * a);
        if (m == Fir || m == Bark) {
            float f = fb(tex, p * 3.43);
            float albedo = .158 + .842 * abs(v.tint);
            float breakup =
                noise(tex, p * vec3(3.8, 2.4, 3.8)) * .314 + noise(tex, p * 9.0) * .224 + .462 * f;
            if (m == Fir && v.tint > (breakup - .372) * 1.74) discard;
            float wet = fb(tex, p * vec3(.296, .103, .314));
            float dust = smoothstep(
                .529, .834, n.y * .466 + .507 * f + .185 * r + .219 * breakup + .361 * (wet - .5));
            if (m == Bark) dust = 0.0;
            c = mix(vec3(.004, .012, .016) * (r + .446), vec3(.16, .276, .424),
                    dust * (.68 * dust + .29)) *
                k * (.114 + .886 * albedo);
        } else {
            float ground = smoothstep(3.23, 9.71, abs(p.z));
            c = celeste * (.262 + .396 * r) * k;
            c += vec3(.483, .281, .17) * pow(a, 3.) * .305;
            float forest = 1.0 - smoothstep(.17, .39, noise(tex, p * .078));
            c *= 1.0 - ground * (.497 * forest + .31);
            if (ground > .01) {
                float groundAO = texture(woodAO, p.xz / 1024.0 + .5).r;
                float ledge = fb(tex, p * vec3(.51, .183, 1.62));
                float rockiness = smoothstep(.55, .843, 1.0 - n.y + .57 * ledge + .187 * r);
                float cliff = 1.0 - smoothstep(.42, .841, n.y + .23 * (ledge - .5));
                vec3 layers = vec3(p.x * .294, p.y * 1.07 + p.x * .427, p.z * .441);
                float shale = fb(tex, layers + nv(tex, p * .231) * 1.893);
                float crag = fb(tex, p * vec3(.641, .171, .514));
                float rime = smoothstep(.389, .746, .618 * shale + .642 * crag - .267 * ledge);
                float wall = smoothstep(.131, .88, 1.0 - n.y + .361 * crag);
                c = mix(c,
                        vec3(.038, .061, .103) * (.217 + 1.44 * shale) +
                            vec3(.103, .182, .291) * rime,
                        wall * ground);
                rockiness = max(rockiness, cliff);
                c *= .34 + .66 * groundAO;
                c = mix(c, vec3(.052, .077, .113) * (.5 + r * .52) * (.371 + .629 * groundAO),
                        rockiness * ground * .431);
            }
            float coach = exp(-sq((q.x + 34.0) / 32.) - sq(abs(p.z) - 1.48) - sq(p.y * .769));
            c += vec3(.65, .168, .038) * coach * .186;
            c *= mix(1., .328,
                     saturate((1.0 - abs(p.z) * .303) * smoothstep(-68., -65., q.x) *
                              (1.0 - smoothstep(3., 5., q.x))));
            if (abs(p.z) < 4.0 && p.y > -.55) {
                c += copper * lampBeam(q) * 4.2;
                if (v.bone == 0.0 && p.y < .01) {
                    float crust = fb(tex, p * vec3(8.7, 6.41, 19.713));
                    float track = smoothstep(.917, 1.722, abs(p.z) + .347 * (crust - .57));
                    float runner = smoothstep(-72., -65., q.x) * (1.0 - smoothstep(3., 5.41, q.x));
                    c *= .49 + .51 * track;
                    c *= 1.0 - .483 * runner * (1.0 - smoothstep(.98, 2.71, abs(p.z)));
                    c += vec3(.112, .184, .287) * track * pow(crust, 4.);
                }
                float sheen = fb(tex, L * vec3(7.0, 23.0, 43.0));
                float lumps = noise(tex, L * vec3(1.66, 3.873, 12.78));
                c *= .561 + .42 * sheen + .454 * lumps;
                c += vec3(1.0, .476, .16) * .123 * smoothstep(-66., -61., q.x) *
                     (1.0 - smoothstep(-17., -12., q.x)) * bell((abs(q.z) - 1.81) * 1.87);
            }
        }
    } else if (m == Stone || m == Darkstone || m == Gravel) {
        float rock = fb(tex, p * 1.37);
        float grain = fb(tex, p * 12.34);
        float wet = fb(tex, p * vec3(.93, .071, 1.2));
        vec3 o = p + (nv(tex, p * 5.16) - .5) * .073 + (nv(tex, p * 19.721) - .5) * .031;
        float tier = o.y + .141 * (noise(tex, p * vec3(.11, .216, .132)) - .5);
        float side = abs(n.z) > .55 ? o.x : o.z;
        float row = tier * 2.609 + .184 * sin(tier * 2.28);
        float id = floor(row);
        float column = side * (1.391 + .286 * hash(vec2(id, 4.0))) + .571 * id;
        column += .157 * sin(column * 1.869) + .092 * sin(column * 3.119);
        vec2 cell = vec2(column, row);
        float x = p.x - 28.0 * floor(p.x / 28.0) - 14.0;
        vec2 polar = vec2(x, p.y + 16.17);
        float radial = length(polar);
        float phi = atan(polar.y, polar.x);
        bool arch = polar.y > 0.0 && radial < 13.31 && p.y > -16.18;
        if (arch)
            cell = vec2(phi * (52.0 / PI),
                          radial < 12.93 ? (radial - 11.62) * .779 : 1.0 + (radial - 12.93) * 2.44);
        if (arch && abs(n.z) < .42) cell.y = o.z * 1.536 + .104 * rock;
        vec2 frac = fract(cell);
        vec2 mortar = min(frac, 1.0 - frac) * vec2(.68, .374);
        float block = hash(floor(cell) + vec2(17.0 * floor(p.x / 28.0) * float(arch), 1.883));
        float joint = min(mortar.x, mortar.y);
        float scale = clamp(size, .006, .15);
        float edge = .013 + .017 * grain + .008 * rock;
        float recess = 1.0 - smoothstep(.004, edge + scale * .46, joint);
        float bevel =
            bell((joint - edge - .011) / (.014 + .269 * scale)) * (1.0 - smoothstep(.055, .163, scale));
        float drift = fb(tex, p * vec3(.191, .033, .153));
        vec3 pore = nv(tex, p * vec3(7.45, 17.74, 9.5) + rock * .59);
        vec3 bump = normalize(n + .496 * (pore - .5) + .262 * (nv(tex, p * 1.471) - .5) +
                                (mortar.y < mortar.x ? vec3(0.0, sign(.5 - frac.y), 0.0)
                                                     : vec3(sign(.5 - frac.x), 0.0, 0.0)) *
                                    bevel * .681);
        float raking = saturate(dot(bump, normalize(vec3(.872, .692, .48))));
        vec3 schist =
            mix(vec3(.065, .088, .121), vec3(.109, .122, .151), smoothstep(.134, .856, block));
        float weather = .384 + .438 * rock + .443 * grain + .171 * block + .263 * drift;
        float drainage = bell((p.x - 8.0 * round((p.x + 5.0) / 8.0) + 5.0) /
                              (.261 + .904 * (1.0 - smoothstep(-8., -1., p.y)))) *
                         smoothstep(-13., -1., p.y);
        float damp = smoothstep(.467, .684, .54 * wet + .32 * drift + .146 * grain + .268 * drainage);
        float sky = smoothstep(-71., -2., p.y);
        float stain = 1.0 - .48 * damp - .181 * drainage;
        float shadow = .52 + .48 * smoothstep(0., 2.31, abs(p.y + 1.52));
        shadow *= 1.0 - .573 * bell((p.y + 17.1) / .811);
        shadow *= 1.0 - .52 * bell((p.y + 2.744) / .516) * bell((abs(x) - 14.0) / 1.94);
        float longScale = fb(tex, p * vec3(.019, .043, .024));
        float grazing = clamp(.467 + .0037 * p.x + .261 * n.x + .383 * longScale, .21, 1.17);
        float occl = arch ? .089 + .911 * smoothstep(-2.29, 2.961, abs(p.z)) : 1.0;
        float light = saturate(.168 + sky * .524 + .29 * raking + .234 * bump.x);
        c = schist * weather * stain * shadow * occl * light * (.121 + sky * .879);
        c *= vec3(.79, .94, 1.187) * (.314 + grazing * .741) * (.616 + .459 * saturate(n.z + .287));
        c *= 1.0 - .396 * recess + .179 * bevel * raking;
        c *= (m == Darkstone ? .812 : 1.) * (.759 + .241 * v.tint);
        float corners = smoothstep(.183, .93, abs(n.z));
        float rise = 1.0 - smoothstep(.91, 3.19, abs(abs(x) - 14.0));
        c *= .814 + .181 * corners + .168 * bump.x;
        c *= 1.0 - .211 * rise * (1.0 - smoothstep(-17., -12., p.y));
        c *= .639 + .64 * longScale;
        c += vec3(.23, .118, .048) * grazing * bell((p.y + 7.91) * .131) * pow(raking, 4.) *
             (.199 + .43 * wet) * sky;
        c += vec3(.047, .091, .155) * damp * bevel * pow(raking, 3.) * sky;
        if (arch) {
            c *= 1.0 - .58 * bell((radial - 12.88) * 11.31);
            c += vec3(.177, .251, .361) * bell((radial - 13.25) / (.061 + .141 * grain)) *
                 smoothstep(.431, .79, polar.y / 13.2) * smoothstep(.312, .618, wet) * max(n.z, .1);
        }
        if (m == Gravel) c = vec3(.033, .041, .062) * (.227 + grain * rock);
    } else {
        // Baked enamel, pitting, oil, brushed metal, and long narrow sources reflected at grazing
        // angles.
        vec3 local = L;
        vec3 wear = nv(tex, local * 7.941);
        float f = fb(tex, local * 2.82);
        vec3 gn = nv(tex, local * 59.);
        vec3 rn = nv(tex, local * 208.0);
        float micro = 1.0 - smoothstep(.0019, .011, size);
        float near = 1.0 - smoothstep(.008, .076, size);
        vec3 brush = nv(tex, local * vec3(14.0, 416.0, 166.0));
        float pits = saturate(.27 + .66 * (gn.x - .334) + .672 * (wear.x - .5) + .944 * (f - .5));
        float scratch = micro * (brush.x - .51) + near * .492 * (gn.z - .5);
        float spec = .16, rough = .292;
        vec3 base = vec3(.028, .035, .044), metal = vec3(.81, .91, 1.0);
        switch (int(m)) {
            case int(Blue):
                base = vec3(.019, .032, .052);
                spec = .102;
                break;
            case int(Buffer):
                base = vec3(.055, .04, .034);
                spec = .138;
                rough = .385;
                break;
            case int(Bearing):
                base = vec3(.047, .044, .036);
                spec = .51;
                rough = .117;
                break;
            case int(Forging):
                base = vec3(.041, .038, .033);
                spec = .234;
                rough = .251;
                break;
            case int(Steel):
                base = vec3(.043, .054, .068);
                spec = .23;
                rough = .211;
                break;
            case int(Silver):
            case int(Tire):
            case int(Polished):
            case int(Track):
                base = vec3(.074, .083, .096);
                spec = m == Polished ? .52 : .32;
                rough = .138;
                break;
            case int(Pilot):
            case int(Red):
                base = vec3(.113, .013, .007);
                spec = .112;
                metal = vec3(1.0, .717, .628);
                break;
            case int(Gold):
            case int(Brass):
                base = vec3(.136, .059, .016);
                metal = vec3(1.11, .66, .213);
                rough = .202;
                spec = .327;
                break;
            case int(Lagging):
            case int(Green):
                base = vec3(.014, .05, .052);
                rough = .228;
                spec = .181;
                break;
            case int(Coal):
            case int(Black):
                spec = .042;
                base = vec3(.011, .013, .018);
                break;
            case int(Wood):
                base = vec3(.092, .03, .016);
                spec = .128;
                break;
            case int(Velvet):
            case int(Maroon):
                base = vec3(.139, .019, .014);
                spec = .126;
                break;
            default:
                break;
        }
        vec3 day = nv(tex, local * vec3(17.0, 1.84, 15.0) + f * .91);
        float runoff = smoothstep(.42, .652, day.r * .47 + wear.y * .21 + .32 * f);
        // Friction is concentrated on the rolling land, bores and oiled bearing faces.
        float hub = length(L.xy);
        float lathe = 0.0, polish = 0.0, oil = 0.0, redScale = 0.0;
        if (wheel || v.bone >= 14.0) {
            float outer = smoothstep(.812, .819, hub);
            polish = m == Tire ? outer * .891 + .092 : 0.0;
            if (m == Bearing) polish = .74;
            float groove = sin(hub * 1514.0 + gn.x * .573) * .47 + .53 * sin(hub * 862.0);
            lathe = groove * micro * (m == Bearing ? .29 : m == Tire ? .174 : 0.);
            oil = .331 * runoff + .73 * bell((hub - .178) * 11.0) + .411 * bell((hub - .672) * 25.0);
            float spun = fb(tex, vec3(normalize(L.xy + vec2(.0001, 0.0)) * 36.0, hub * 7.0));
            oil += .476 * smoothstep(.51, .739, spun);
            redScale = smoothstep(.65, .82, .396 * f + .37 * wear.z + .27 * gn.r + .127 * rn.b);
        }
        if (link) {
            float eye =
                length(vec2(v.bone == 6.0 || v.bone == 12.0 ? min(abs(L.x), abs(L.x - 3.47))
                                                          : abs(L.x - 1.79 * round(L.x / 1.79)),
                              L.y));
            float boss = 1.0 - smoothstep(.153, .235, eye);
            float scuff = fb(tex, local * vec3(4.6, 287.0, 68.0));
            lathe = mix(scuff - .47, .39 * sin(eye * 1712.0 + .311 * rn.y), boss) * micro;
            float lube = fb(tex, local * vec3(25.0, 6.0, 44.0) + vec3(.846 * L.y, 0.0, 0.0));
            oil = .47 * smoothstep(.396, .742, lube) + boss * (.33 + .61 * runoff) +
                  .287 * bell((eye - .139) * 114.0);
            polish = m == Bearing ? .98 : m == Steel ? .36 : m == Forging ? .21 : .04;
            if (m == Iron && eye > .214) oil += .478;
        }
        if (m == Track) polish = .91 * smoothstep(-.013, 0., L.y);
        oil = saturate(oil);
        if (m == Tire) spec = .119;
        if (m == Track) spec = .072;
        if (m == Red) base = mix(base, vec3(.043, .031, .022), redScale);
        spec = mix(spec, .649, polish);
        rough = mix(rough + .13 * (pits - .3) + .082 * scratch, .082, polish);
        rough = clamp(rough - .069 * oil + .027 * lathe, .07, .519);
        float erosion = (.034 + .037 * spec) * near * (1.0 - .721 * polish);
        n = normalize(n +
                      erosion * ((wear - .5) * .41 + near * .59 * (gn - .5) +
                                 micro * (rn - .5) * .809 + (brush - .5) * micro * .294) +
                      vec3(0.0, lathe * .012, 0.0));
        vec3 r = reflect(d, n);
        float ndv = saturate(dot(-d, n)), fres = pow(1.0 - ndv, 4.);
        vec3 shadowCoord = lightspace(p + n * .008);
        vec2 uv = shadowCoord.xy * vec2(.5, -.5) + .5;
        float sh = 0.0;
        float ss = 0.0;
        for (float i = 0.0; i < 7.0; i++) {
            float a = i * 2.39996 + 1.17;
            vec2 k = vec2(cos(a), sin(a)) * sqrt((i + .073) / 7.);
            sh += texture(depth,vec3(uv + k * (.0047 / u.lighting.w),shadowCoord.z - .000041)) /
                  7.0;
            ss += texture(depth,vec3(uv + k * (.028 / u.lighting.w),shadowCoord.z - .000273)) /
                  7.0;
        }
        sh = mix(ss, sh, .54);
        sh = mix(1., sh, smoothstep(.0, .075, min(.5 - abs(uv.x - .5), .5 - abs(uv.y - .5))));
        float side = smoothstep(.23, 1.176, abs(q.z));
        float under = .259 + .741 * smoothstep(.128, 1.263, abs(q.z));
        float cavity = mix(under, 1., smoothstep(1.16, 1.82, p.y)) * (.366 + .634 * sh);
        if (wheel || link || (p.y < 1.774 && chassis)) {
            // Visibility of the ground and sky cut by the running plate and the wheel centres.
            float rad = length(vec2(q.x - 1.79 * round(q.x / 1.79), q.y - .82));
            float plate = 1.0 - smoothstep(1.26, 1.726, p.y);
            float inside = smoothstep(.472, 1.413, abs(q.z));
            cavity *= (.517 + .483 * plate) * (.45 + .55 * inside);
            if (wheel) {
                vec2 delta = q.xy - u.poses[5].xy + vec2(u.train.x, 0.0);
                float h = abs(delta.y);
                float occl = 1.0 - smoothstep(.048, .239, h);
                float head = length(vec2(delta.x - 1.79 * round(delta.x / 1.79), delta.y));
                float shadow = max(occl * (1.0 - smoothstep(.01, .26, max(delta.x, -delta.x - 3.58))),
                                   1.0 - smoothstep(.131, .288, head));
                cavity *= 1.0 - .826 * shadow;
                base *= 1.0 - .657 * shadow;
            }
            if (v.bone == 5.0 || v.bone == 11.0) {
                vec2 a = spin(q + vec3(u.train.x, 0.0, 0.0) - u.poses[6].xyz, -u.poses[6].w).xy;
                cavity *=
                    1.0 - .711 * (1.0 - smoothstep(.032, .144, abs(a.y))) * smoothstep(-.21, -.09, a.x);
            }
        }
        float direct = saturate(dot(n, u.lighting.xyz)) * sh;
        vec3 diffuse = (celeste * (.46 + .28 * n.y) + vec3(.29, .148, .063) * max(-n.y, 0.)) *
                         (.216 + .784 * cavity);
        diffuse += vec3(1.01, .584, .328) * direct;
        diffuse += vec3(.101, .157, .219) * saturate(.66 * n.x + .41 * n.z);
        vec3 refl =
            mix(vec3(.009, .023, .043), vec3(.133, .249, .416), smoothstep(-.08, .26, r.y));
        refl += vec3(.114, .217, .377) * bell((r.y + .199) * 7.8);
        // Reflections in the forest, a grazing break through the trees
        float forest = fb(tex, (p + 16.0 * r) * vec3(.193, .029, .146));
        float darken = 1.0 - .66 * smoothstep(.39, .653, forest) * (1.0 - smoothstep(.185, .782, r.y));
        refl *= darken;
        float breakLight = bell((r.y - .094) / (.035 + rough * .409));
        float band = smoothstep(.414, .826, noise(tex, vec3((p.x + 12.0 * r.x) * .254, 1.45, 7.0)));
        refl += vec3(.974, .513, .196) * breakLight * band * 2.104;
        // Long reflected openings between banks of trees and reflected snow at grazing angles.
        vec3 ice = normalize(vec3(-.56, .23, .91));
        vec3 rim = normalize(vec3(.61, .272, .796));
        float width = rough * rough;
        refl +=
            vec3(.428, .799, 1.342) * exp(-sq(r - ice) / (.021 + width)) * .105 / (.031 + width);
        refl += vec3(1.19, .637, .324) * exp(-sq(r - rim) / (.007 + width)) * .074 / (.018 + width);
        refl += vec3(4.68, 2.57, 1.31) * exp(-sq(r - u.lighting.xyz) / (.01 + width)) * sh * .13 /
                (.026 + width);
        float gate = fb(tex, vec3((p.x + 9.0 * r.x) * .33, p.y * .382 + r.y * 4.7, r.z * 7.1));
        float strip = bell((r.y + .079 - .121 * r.x) / (.023 + rough * .383));
        refl += vec3(.304, .499, .783) * strip * smoothstep(.369, .658, gate) *
                (.476 + .274 / (rough + .03));
        float glint = bell((r.x + .159 - .084 * r.y) / (.011 + .169 * rough));
        refl += vec3(1.176, .691, .286) * glint * smoothstep(.412, .717, gate) * (.071 / width);
        if (p.y < 1.64 && abs(q.z) < 1.49 && q.x < 3.48 && q.x > -8.175) {
            float roof = q.z + r.z * (1.668 - p.y) / max(.006, r.y);
            float occluded = smoothstep(.01, .3, r.y) * (1.0 - smoothstep(1.153, 1.424, abs(roof)));
            refl *= 1.0 - .941 * occluded;
            refl += vec3(.185, .259, .343) * max(-r.y, 0.) * (.32 + .93 * gate);
        }
        refl *= .089 + .911 * cavity;
        float tarnish = saturate(pits * 1.66 + .524 * scratch);
        float patina = (1.0 - .46 * tarnish) * (1.0 - .377 * oil) * (1.0 + .22 * lathe);
        base = mix(base, vec3(.13, .043, .011), smoothstep(.621, .95, pits) * near * .739);
        c = base * diffuse * (.69 + .651 * wear.z) * patina +
            metal * refl * (spec + .331 * fres) * patina;
        if (wheel || link) {
            c *= link ? 1.73 : 1.349;
            // Low light through gaps on the southern side of the cutting. The
            // most important opening sits opposite the first camera station.
            float gleam = bell((p.x + 165.07 + .396 * (p.y - .791) + .91 * (r.x - .445)) / 1.094);
            float aperture = bell((r.x - .417) / (.092 + .881 * rough));
            float bounce = bell((r.y + .086) / (.060 + .448 * rough));
            float snowBand = bell((r.y + .309) / (.071 + rough * .98));
            float source = saturate(.089 + gleam + .853 * band);
            float exposed = (.419 + .61 * cavity) * smoothstep(.613, 1.061, abs(q.z));
            vec3 sky = vec3(.207, .39, .682) * (.389 + snowBand) +
                         vec3(.359, .542, .877) * bounce * (.213 + .858 * gate);
            vec3 shine =
                vec3(1.768, .812, .256) * source * (.14 + .921 * aperture) * (.097 + .72 * bounce);

            float hard = glint * (.019 + .121 / (.119 + rough)) * saturate(1.346 * gate);
            if (link) {
                // Oil pools in the turned recess and along the lower bevel.
                float eye =
                    length(vec2(v.bone == 6.0 || v.bone == 12.0 ? min(abs(L.x), abs(L.x - 3.47))
                                                              : abs(L.x - 1.79 * round(L.x / 1.79)),
                                  L.y));
                float streak = smoothstep(.431, .721, .72 * day.r + .431 * wear.z);
                float sheen = fb(tex, local * vec3(77.21, 14.23, 47.33));
                float pool = saturate(.736 * bell((eye - .137) * 61.0) +
                                      .474 * bell((eye - .081) * 63.0) + .447 * streak);
                float lick = bell((r.y + .119 + .344 * r.x) / .068);
                c += vec3(1.12, .526, .173) * gleam * bell((r.x - .422) / .241) *
                     smoothstep(.14, .612, n.z) * (.058 + .621 * spec) * (.536 + 1.56 * lick) *
                     (.287 + .979 * sheen);
                c *= max(.16, 1.0 - .781 * pool);
                c += refl * .134 * smoothstep(.521, .691, sheen) * pool;
            }
            c += (sky + shine + vec3(1.282, .711, .393) * hard) *
                 (.067 + spec + .37 * polish + .19 * fres) * exposed * (1.0 - .51 * oil);
            if (m == Red)
                c += vec3(.058, .016, .009) * (.186 + gleam * .536) *
                     saturate(dot(n, normalize(vec3(.717, -.34, .768))));
            if (m == Red) c *= .619 + .289 * wear.x;
            if (m == Tire) {
                float radial = dot(normalize(L.xy + vec2(.01)),
                                   normalize(spin(vec3(r.xy, 0.0), -u.poses[int(v.bone)].w).xy + .0001));
                c += vec3(.304, .471, .696) * (.118 + .821 * pow(abs(radial), 6.)) *
                     (.19 + .81 * gate) * (.16 + .29 * source);
                float flange = bell((hub - .765) / .013);
                c *= 1.0 - .423 * flange * runoff;
                c *= 1.0 - .451 * bell(p.y / .024);
            }
            float glint = bell((r.y + .024) / (.031 + rough * .359));
            float wash = smoothstep(.284, .648,
                                    fb(tex, vec3(.274 * p.x + 4.1 * r.x, 1.36 * p.y, r.y * 4.12)));
            vec3 streak =
                mix(vec3(.149, .297, .507), vec3(.94, .497, .173), smoothstep(.423, .631, gate));
            c += streak * glint * wash * (.143 + polish + .736 * spec) * (.32 + .68 * cavity);
            if (m == Tire) c += vec3(.057, .103, .144) * (.284 + gate) * (.64 + .436 * lathe);
            float wet = smoothstep(.426, .748, oil + .173 * wear.y);
            c += refl * (.091 * wet + .029 * polish) * (1.0 + .53 * lathe);
            c *= 1.0 - .367 * smoothstep(.06, .58, oil) * float(m == Red);
        }
        if (m == Track || (v.bone == 0.0 && abs(p.z) < 1.01 && p.y > -0.3)) {
            float ax = abs(q.x - clamp(round(q.x / 1.79), -2., 0.) * 1.79);
            float sh = 1.0 - .973 * bell(ax / .181);
            c *= mix(1., sh * (.29 + .294 * (1.0 - bell(ax / .426))),
                     smoothstep(-10., -8., q.x) * (1.0 - smoothstep(3.98, 4.92, q.x)));
            c *= .71 + .319 * polish;
            c += vec3(.099, .147, .217) * (.094 + .906 * sh) *
                 (.119 + .869 * smoothstep(-.056, -.021, p.y)) * (.446 + .97 * gate);
        }
        // Oil accumulates in narrow grooves. Runoff on the jacket starts at the bands.
        float sleeve = abs(fract((L.x + 4.57) / 1.073 + .5) - .5) * 1.073;
        float jacket = smoothstep(-5., -4.19, L.x) * (1.0 - smoothstep(1.711, 1.84, L.x));
        float seam = min(mix(1., sleeve, jacket), min(abs(L.x - 1.86), abs(L.x - 3.368)));
        float drainage = fb(tex, local * vec3(41.0, 1.767, 1.291));
        float droplets = noise(tex, local * vec3(221.0, 87.0, 81.0));
        float grime = bell(seam / (.056 + .074 * f)) * .663 + smoothstep(.525, .759, drainage) * .433;
        float soot = smoothstep(2.621, 3.872, L.y) * smoothstep(-4.883, -.639, L.x) *
                     smoothstep(.288, .698, f) * .549;
        float wet = smoothstep(.498, .647, drainage + .191 * (f - .5));
        if (L.y > 1.764 && L.x > -7.681) {
            float raised = (m == Gold || m == Brass || m == Silver || m == Steel) ? .267 : 1.;
            c *= 1.0 - saturate((grime + soot) * raised * .824);
            c += refl * (wet * .046 + .157 * micro * wet * smoothstep(.737, .846, droplets)) * raised;
            c += vec3(.085, .039, .017) * bell((seam - .081) / .014) * smoothstep(.42, .662, gn.r) *
                 near;
        }
        if (m == Polished || m == Tire || m == Steel) {
            float oil = smoothstep(.433, .673, f + .416 * (wear.x - .5));
            float grind = bell((brush.y - .824) * 25.0);
            c *= 1.0 - .39 * oil;
            c += refl * (.017 + .034 * oil + grind * .084 * micro);
        }
        if (m == Blue || m == Iron || m == Green) {
            float coal = smoothstep(.26, .924, drainage + wear.y * .24);
            c *= 1.0 - .33 * coal;
            c += vec3(.109, .171, .244) * saturate(n.y) * .173 * near * smoothstep(.447, .699, f);
        }
        // The cab and each car shadeRing a soft amber pool on the ironwork.
        if (chassis)
            c += vec3(.073, .018, .004) * bell((L.x + 5.811) * .889) * bell((L.y - 2.684) * 1.794);
        if (m == Wood || m == Maroon || m == Velvet) {
            c *= .561 + .679 * drainage;
            float car = round((L.x + 23.72) / 17.64);
            float wx = (L.x + 23.72 - car * 17.64) / 1.318;
            float v = hash(vec2(round(wx) + 13.73, car + 1.27));
            c += vec3(.173, .048, .007) * bell((L.y - 2.286) * 5.127) * (.417 + .683 * wear.x) *
                 bell(fract(wx + .5) - .5) * (.368 + .681 * v);
            if (L.y > 2.288) c += vec3(.055, .013, .002) * (.466 + v) * bell((L.y - 2.821) * 2.6);
        }
        if (chassis && L.x > 3.351) {
            vec2 face = L.yz - vec2(2.656, 0.0);
            float a = atan(face.y, face.x);
            float rr = length(face);
            float ash = fb(tex, local * vec3(13.29, 1.26, 19.71) + vec3(0.0, wear.z, 0.0));
            float drip = fb(tex, local * vec3(17.89, 6.37, 78.2) + vec3(.292 * wear.y));
            float halo = abs(fract(a * 44.0 / (2.0 * PI) + .5) - .5);
            float line = abs(fract(a * 10.0 / (2.0 * PI) + .5) - .5);
            float joint = bell((rr - .925) / .052) * bell(halo * 3.71) +
                          bell((rr - .813) / .114) * bell(line * 11.4);
            float seam =
                bell((rr - .801) / .061) + bell((rr - .299) / .048) * smoothstep(3.66, 3.899, L.x);
            if (rr < 1.086 && L.x < 3.864 && m != Gold) {
                float runs = smoothstep(.482, .737, ash + .49 * (drip - .5));
                float soot = saturate(.115 + joint * .71 + seam * .476 + .486 * runs +
                                      .23 * smoothstep(2.514, 3.462, L.y));
                if (m == Iron || m == Blue)
                    c *= 1.0 - .724 * soot;
                else
                    c *= 1.0 - .49 * soot;
                c += vec3(.136, .052, .019) *
                     smoothstep(.617, .831, .539 * wear.r + .189 * gn.b + .39 * drip) * joint;
                c += refl * .064 * smoothstep(.559, .726, drip) * runs;
            }
            if (m == Pilot) {
                float edge = min(.206 - abs(L.y - 1.391), 1.356 - abs(L.z));
                float bolt = abs(fract((L.z + 1.301) / .1082 + .5) - .5);
                float rust = bell(bolt * 5.1) * bell((L.y - 1.353) * 14.0);
                float chip = smoothstep(.61, .829,
                                        .171 * rn.x + .342 * gn.b + .348 * wear.x + .31 * drip +
                                            .179 * rust + .29 * bell(edge / .038));
                c = mix(c, vec3(.039, .023, .014) * (.47 + gn.x) + refl * .091, chip);
                c *= .68 + .427 * ash;
                c *= 1.0 - .521 * rust;
            }
            if (m == Buffer) {
                vec2 buf = L.yz - vec2(1.36, copysign(.879, L.z));
                float r = length(buf);
                float scrape = fb(tex, vec3(buf.x * 162.0, buf.y * 24.0, ash * 2.451));
                float contact =
                    1.0 - smoothstep(.094, .172, r + .074 * (wear.z - .53) + .093 * (scrape - .5));
                float rim = bell((r - .191) / .024);
                c *= .419 + .653 * contact;
                c += refl * (.067 + scrape * .246) * contact +
                     .083 * vec3(.653, .218, .089) * rim * drip;
                c += celeste * .247 * smoothstep(.149, .239, buf.x + .061 * gn.b) *
                     saturate(.7 + .98 * (wear.z - .51));
            }
        }
        if (m == Lagging) {
            float strake = fb(tex, vec3(L.x * 93.7, L.y * 4.0, L.z * 1.214));
            float wet =
                smoothstep(.53, .662, strake + .132 * (day.g - .5)) * smoothstep(2.13, 3.43, L.y);
            c *= 1.0 - .711 * bell(seam / .096) - .21 * soot;
            c += refl * (.021 + .074 * wet) * (.54 + .52 * gn.r);
            c *= .714 + .427 * fb(tex, vec3(L.x * 2.514, L.y * 1.52, L.z * 2.317));
            float cut = fb(tex, vec3(.081 * p.x + r.x * 3.71, 2.613, r.z * 4.184));
            float strip = bell((r.y - .32) / .242);
            c += vec3(.161, .244, .341) * strip * (.4 + wet * .49) * smoothstep(.319, .673, cut) *
                 (.246 + .751 * strake);
            c += vec3(.164, .059, .016) * bell((L.x + 4.882) * 1.043) * max(-r.x, 0.) *
                 (.46 + .353 * wet);
        }
        if (m == Headlamp || m == Port || m == Redlamp) {
            // Fresnel glass sits proud of the tarnished reflector. Only the filament clips.
            bool primary = m == Headlamp;
            vec2 lens = primary ? (L.yz - vec2(3.647, 0.0)) / .259
                                  : (L.yz - vec2(2.019, copysign(1.034, L.z))) / .1256;
            float rad = length(lens);
            float angle = atan(lens.x, lens.y);
            vec2 lateral = normalize(lens + vec2(.0001, 0.0));
            // Bend the ray at each moulded annular facet. The emitter lies
            // in front of the silvered bowl, separated by a dark support.
            float row = rad * (primary ? 9.7 : 6.3);
            float ridges = fract(row);
            float slope = (ridges - .47) * (.071 + rad * .208);
            vec2 refracted = d.yz * .683 - lateral * (slope + .122 * rad);
            vec2 filament = lens + refracted * .594 + vec2(.037, primary ? .028 : -.067);
            vec2 bowl = lens + refracted * (1.418 - .79 * rad * rad);
            float r = length(bowl);
            float axis = exp(-6.71 * sq(d.yz));
            float core = length(filament * vec2(.946, 1.185));
            vec2 toLamp = bowl / (.38 + dot(bowl, bowl));
            vec2 reflected = refracted + toLamp * (.169 + .095 * rad);
            float glint = exp(-29.1 * dot(reflected, reflected));
            float caustic = bell((r - .49 - .266 * d.y) / .113) + .42 * bell((r - .798) / .052);
            float ring = bell((ridges - .18) / (.088 + size * 12.0));
            float housing = 1.0 - smoothstep(.829, .983, rad);
            float inner = 1.0 - smoothstep(.729, .967, length(lens + d.yz * .294));
            float arm = bell((bowl.y + .098) * 19.) * (1.0 - smoothstep(-.08, .146, bowl.x));
            float mirror =
                (.109 + .231 * caustic + .316 * glint + .198 * ring + .38 * glint * caustic);
            mirror *= .673 + .23 * cos(angle * 2.0 - .817) + .394 * wear.y;
            mirror *= .249 + .751 * inner;
            mirror *= 1.0 - .799 * arm;
            float mantling = (.026 + .124 * bell((rad - .927) / .017) + mirror * housing);
            vec3 glass = vec3(1.236, .506, .16) * mantling * (.731 + .916 * axis);
            float hot =
                (26.1 * bell(core * 9.34) + 2.29 * bell(core * 4.57) + .418 * bell(core * 2.718));
            hot *= .537 + .691 * axis;
            glass += vec3(1.341, .676, .234) * hot * (.634 + .391 * ring);
            float stain = fb(tex, local * vec3(34.0, 6.0, 66.0));
            float fog = smoothstep(.561, .806, stain + .15 * gn.y) * smoothstep(.64, 1., rad);
            glass *= 1.0 - .619 * fog;
            glass += vec3(.147, .224, .312) * fog;
            glass += vec3(.239, .448, .674) * bell((lens.x + .146 * lens.y - .661) * 22.0) *
                     smoothstep(-.67, .19, lens.y);
            glass += refl * (.052 + .171 * fres);
            if (!primary) glass *= L.z > 0.0 ? vec3(.246, .201, .158) : vec3(.113, .093, .087);
            c = m == Redlamp ? vec3(3.61, .073, .004) : glass;
        } else if (m == Lit || m == Dim || m == Light) {
            c = compartment(L, d, r, refl, v.tint, m, tex, u.image.z);
        } else {
            vec3 bulb = q - vec3(3.846, 3.641, 0.0);
            vec3 pl = q - vec3(3.831, 2.023, copysign(1.038, q.z));
            if (L.x > 3.41 && L.x < 3.786 && m != Gold) {
                float r = length(L.yz - vec2(2.656, 0.0));
                float shadeRing = bell((r - .782) / .092) * .419 + bell((r - .302) / .111) * .284;
                shadeRing += bell((abs(L.y - 2.656) - .387) / .063) * smoothstep(-.348, .087, L.z) * .426;
                c *= 1.0 - saturate(shadeRing);
            }
            c += copper * (.075 / (.097 + sq(bulb)) + .029 / (.084 + sq(pl))) * (.103 + spec);
            c += copper * lampBeam(q) * base * 3.0;
        }
    }
    c = air(c, p, d, dist, tex, u.image.z);
    vec2 tip = .5+.5*shutterEnd.xy/max(.01,shutterEnd.z);
    vec2 travel = tip-gl_FragCoord.xy/u.image.xy;
    motion = travel * min(1.,.047/max(length(travel),.000001));
    result = vec4(max(c,0.),z);
    #elif defined(GLAZE)
    vec3 d = normalize(v.p - u.eye.xyz);
    vec3 l = v.local;
    vec3 pane = nv(tex, l * vec3(4.07, 2.147, 1.43));
    vec3 n = normalize(vec3((pane.xy - .5) * .041, 1.0));
    vec3 r = reflect(d, n);
    float angle = saturate(abs(dot(d, n)));
    float fres = .054 + .901 * pow(1.0 - angle, 4.11);
    float a = fb(tex, l * vec3(76.0, 2.7, 5.0));
    float etch = fb(tex, l * vec3(29.0, 33.0, 11.0));
    float rivulet = fb(tex, l * vec3(219.0, 17.19, 71.0) + pane.y * .7);
    float car = round((l.x + 23.72) / 17.64);
    float x = l.x + 23.72 - car * 17.64;
    float border = min(min(l.y - 2.321, 3.322 - l.y), .506 - abs(x - round(x / 1.318) * 1.318));
    if (l.x > -8.0) {
        border = min(min(l.y - 2.831, 3.658 - l.y), .398 - min(abs(l.x + 6.481), abs(l.x + 5.429)));
    }
    float frost = smoothstep(.38, .721, .471 * etch + .316 * rivulet + .284 * a) *
                  exp(-max(0., border) * 11.4);
    float wet = smoothstep(.54, .669, a + .136 * (rivulet - .44));
    vec3 pos = v.p + r * 67.0;
    float pines = fb(tex, pos * vec3(.247, .036, .242));
    float dust = fb(tex, pos * vec3(.062, .017, .043));
    float h = r.y + .189 * (dust - .5);
    vec3 sky = mix(vec3(.014, .038, .073), vec3(.203, .369, .591),
                     smoothstep(-.25, .15, h + .359 * (pines - .5)));
    float blue = 1.0 - smoothstep(.121, .344, h + .031 * (pines - .54));
    sky *= 1.0 - .731 * blue * smoothstep(.421, .617, pines);
    sky += vec3(.724, .312, .146) * bell((h - .127) * 21.0) * smoothstep(.468, .672, dust);
    vec3 reflected =
        sky * (fres + .332 * wet + .182 * v.tint) + vec3(.149, .211, .297) * frost * .65;
    float opacity = clamp(.129 + fres + .286 * frost + .183 * wet + .118 * v.tint, .073, .941);
    vec3 tree = nv(tex, vec3(pos.x * .823, pos.y * .039, pos.z * .551));
    float skyLine = smoothstep(.394, .69, dust + .262 * (tree.z - .5) - .12 * (pines - .5));
    opacity = saturate(opacity + .203 * skyLine + .134 * frost);
    reflected += vec3(.061, .125, .219) * skyLine * (.46 + .698 * a + .73 * wet);
    float skyAccess = .37 + .63 * (1.0 - smoothstep(17., 53., length(v.p - u.eye.xyz)));
    reflected *= skyAccess * .831;
    opacity *= mix(.861, 1., skyAccess);
    result = vec4(vec3(reflected), float(opacity));
    #elif defined(SKY)
    vec3 d = ray(screen);
    float y = max(d.y, 0.);
    vec3 c = mix(horizon(d), vec3(.003, .012, .046), smoothstep(.026, .53, y));
    vec3 q = d / (.059 + y);
    q.x += u.image.z * .003;
    float t = fb(tex, q * vec3(1.52, .71, 3.4));
    float t2 = fb(tex, q * vec3(4.82, 1.0, 12.4) + 17.);
    float wisps = smoothstep(.37, .69, .61 * t + .39 * t2) * smoothstep(.012, .179, y);
    c = mix(c, mix(vec3(.956, .497, .332), vec3(.089, .164, .312), smoothstep(.068, .233, y)),
            wisps * .56);
    float shear =
        fb(tex, vec3(d.x * 3.77 + .066 * u.image.z, d.y * 36.78 + d.x * 1.427, d.z * 19.81));
    float veilIce =
        fb(tex, vec3(d.x * 8.83 + .031 * u.image.z, d.y * 171.2 + 8.11 * d.x, d.z * 11.72) +
                    .78 * shear);
    float under = smoothstep(.417, .671, .61 * shear + .39 * veilIce) * smoothstep(.08, .251, y);
    c = mix(c, vec3(.075, .136, .213) * (.621 + .715 * veilIce), .48 * under);
    vec3 moonDir = normalize(vec3(.954, .284, -1.0));
    float m = length(d - moonDir);
    // Thin wind-sheared ice clouds pass in front of a gibbous moon.
    vec3 tangent = normalize(cross(moonDir, vec3(0.0, 1.0, 0.0)));
    vec2 uv = vec2(dot(d, tangent), dot(d, cross(tangent, moonDir))) / .0104;
    float moon = 1.0 - smoothstep(.0097, .0112, m);
    vec3 sphere = vec3(uv, sqrt(max(0., 1.0 - dot(uv, uv))));
    float sunward = dot(sphere, normalize(vec3(.718, -.467, .56)));
    float phase = smoothstep(-.112, .198, sunward);
    float maria = fb(tex, sphere * 3.46 + nv(tex, 1.89 * sphere) * 1.641);
    float maria2 = fb(tex, sphere * 16.31);
    float value = (.414 + .657 * smoothstep(.352, .648, maria) + .282 * maria2) *
                  (.76 + .234 * saturate(sunward));
    float cirrus =
        fb(tex, vec3(d.x * 7.12 - u.image.z * .026, (d.y + .092 * d.x) * 94.58, d.z * 14.67));
    float veil = smoothstep(.362, .683, cirrus) * (.15 + .5 * wisps);
    vec3 cold = vec3(.050, .118, .233);
    c = mix(c, cold, smoothstep(.163, .318, y) * .367);
    c += vec3(.39, .508, .642) * (.146 * exp(-m * 11.0) + .29 * exp(-m * 48.0));
    vec3 face = mix(vec3(.118, .168, .236), vec3(.986, 1.122, 1.287) * value, phase);
    c = mix(c, face, moon);
    c = mix(c, vec3(.165, .237, .327) + vec3(.172, .095, .048) * exp(-m * 23.0),
            veil * smoothstep(.159, .224, y));
    c += vec3(.91, .419, .104) * exp(-5.4 * length(d - normalize(vec3(.742, .042, -1.0)))) *
         (1.0 - smoothstep(.131, .256, y));
    result = vec4(vec3(c), 5500.);
    #elif defined(VOLUME)
    vec3 d = ray(screen), cam = u.eye.xyz - vec3(u.train.x, 0.0, 0.0);
    float time = u.image.z;
    float far = float(texture(world, screen).a) / dot(d, u.fw.xyz);
    float seed = fract(hash(gl_FragCoord.xy) + .5 + u.fw.w * u.image.y * .5);
    vec3 col = vec3(0.0);
    float opacity = 0.0;
    float smokeCoc = 0.0;
    vec3 mouth = sprung(vec3(2.47 + u.train.x, 4.455, 0.0), 1.0) - vec3(u.train.x, 0.0, 0.0);
    vec3 local = cam - mouth;
    vec2 h = boxInterval(local, d, vec3(-107.0, -.067, -16.0), vec3(1.01, 37.0, 19.0), far);
    if (h.y > h.x) {
        float tRay = h.x;
        for (float iter = 0.0; iter < 375.0 && tRay < h.y && opacity < .997; iter++) {
            vec3 enter = local + d * tRay;
            float reach = length(enter);
            float ds = clamp(.016 + .0176 * reach, .019, .744);
            float trail = max(-enter.x, 0.);
            float rise = 1.52 * sqrt(trail) + .023 * trail;
            float bound = .62 + .953 * sqrt(trail) + .092 * trail;
            float emptySpace =
                max(abs(enter.z) - bound - .15 * rise, abs(enter.y - rise) - bound - .924);
            if (reach > 2.6) ds = max(ds, min(1.16, .41 * emptySpace));
            ds = min(ds, h.y - tRay);
            float z = tRay + seed * ds;
            tRay += ds;
            vec3 p = local + d * z;
            float downstream = -p.x;
            // Follow the upward drift of the older, entrained exhaust.
            float drift = smoothstep(.36, 5.73, downstream);
            float handoff = smoothstep(1.927, 6.135, downstream);
            vec3 residual =
                p - vec3(0.0, drift * (.514 + .19 * sin((time - .0925 * downstream) * 4.143)), 0.0);
            vec3 fluid = vec3(0.0);
            if (handoff < 1.0) fluid = ventProperties(residual, time, tex);
            vec2 wake = vec2(0.0);
            if (handoff > 0.0) wake = exhaust(p + vec3(2.47, 4.455, 0.0), time, tex);
            float density = mix(fluid.x, wake.x, handoff);
            if (density < .00061) continue;
            float a = 1.0 - exp(-ds * density);
            vec3 tone = vec3(0.0);
            if (fluid.x > 0.0) {
                float white = fluid.z;
                float amount = fluid.y;
                vec3 ambient = mix(vec3(.011, .019, .028), vec3(.034, .056, .088), white);
                vec3 fill = mix(vec3(.122, .168, .203), vec3(.373, .47, .591), white);
                tone = ambient + fill * pow(amount, 1.714);
                tone += vec3(.597, .282, .14) * pow(amount, 4.11) * (.137 + .863 * white);
                // The cold backlit rim scatters more light into the side view.
                float mu = dot(d, normalize(vec3(.871, 1.0, -.528)));
                float phase = mix(.722, 1.25, smoothstep(-.579, .404, mu));
                tone *= fluid.x * (1.0 - handoff) * mix(phase, 1., smoothstep(.86, 3.96, reach));
            }
            if (wake.x > 0.0) {
                float advance = clamp((.36 + downstream) * .046, .181, 1.979);
                vec3 toLight = normalize(vec3(.64, 1.0, -.45));
                float extinction =
                    exhaust(p + vec3(2.47, 4.455, 0.0) + toLight * advance, time, tex).x;
                float shadow = exp(-.936 * extinction * advance);
                vec3 body =
                    mix(vec3(.019, .032, .047), vec3(.53, .683, .837), pow(wake.y, 1.588));
                body *= .642 + .447 * shadow;
                body += vec3(.878, .374, .157) * pow(wake.y, 4.89) * shadow;
                body += vec3(.134, .089, .067) * shadow * (1.0 - wake.y) *
                        smoothstep(1.1, 6., downstream);
                tone += body * wake.x * handoff;
            }
            tone /= density;
            tone = mix(tone, vec3(.118, .219, .379), 1.0 - exp(-z * .00081));
            float weight = a * (1.0 - opacity);
            col += tone * weight;
            float depth = z * dot(d, u.fw.xyz);
            smokeCoc += min(.028, u.focus.y * abs(1.0 - u.focus.x / max(depth, .1))) * weight;
            opacity += weight;
        }
    }
    // Change the lens only in pixels actually covered by exhaust.
    float uncovered = min(.028, u.focus.y * abs(1.0 - u.focus.x / max(.1, far * dot(d, u.fw.xyz))));
    float focusDelta = (smokeCoc - opacity * uncovered) * (2.0 - opacity);
    // Ground-hugging mist, advected across the line. Integrate only up to
    // the nearest opaque hit so each arch interrupts the fog at its own depth.
    if (far > 56.0 && d.y < .205) {
        float end = min(far, 412.);
        float dt = (end - 32.0) / 15.0;
        float haz = 0.0;
        float rim = 0.0;
        for (float i = 0.0; i < 15.0; i++) {
            float r = 32.0 + (i + seed) * dt;
            vec3 w = u.eye.xyz + d * r;
            if (w.y > 16.0 || w.y < -95.0) continue;
            w.x += time * 1.423;
            w.z -= time * .414;
            vec3 coarse = nv(tex, w * vec3(.016, .027, .013));
            float layer = bell((w.y + 34.0 + 19.0 * (coarse.g - .54) - .044 * w.z) / 19.);
            float streak = bell((w.y + 12.0 - 10.0 * coarse.b) / 7.9);
            float rho = fb(tex, w * vec3(.021, .091, .013) + coarse * 1.031);
            float weight = smoothstep(.349, .718, rho);
            float a = dt * weight * (.0051 * layer + .00142 * streak) * smoothstep(51., 148., r);
            haz += a;
            rim += a * (1.39 - .876 * coarse.b);
        }
        float a = 1.0 - exp(-haz);
        col += vec3(.123, .209, .312) * rim / max(haz, .001) * a * (1.0 - opacity);
        opacity += a * (1.0 - opacity);
    }
    vec2 g = boxInterval(cam, d, vec3(-13.0, -.111, -2.982), vec3(3.57, 2.136, 2.982), far);
    if (g.y > g.x) {
        float ds = (g.y - g.x) / 19.0;
        for (float i = 0.0; i < 19.0; i++) {
            vec3 p = cam + d * (g.x + ds * (i + seed));
            float age = (3.18 - p.x) * .092;
            vec3 k = vec3((time - age) * 9.63, p.y * 1.792 - time * .86, abs(p.z) * 1.489);
            vec3 warp = nv(tex, k * .93) - .5;
            float f = fb(tex, k + 1.421 * warp);
            float pulse = .5 + .5 * cos(2.0 * ((time - age) * 9.633 / .82 - .931) + (p.z < 0.0 ? PI : 0.0));
            float width = (.132 + age * .411) * (.914 + .31 * pulse);
            float across = sq(vec2(p.y - .371 - .522 * age, abs(p.z) - 1.364 - .22 * age));
            float density = exp(-across / sq(width)) * smoothstep(.304, .687, f) * exp(-age * 1.647);
            density *= smoothstep(-.131, .34, p.y) * smoothstep(-.19, .37, 3.31 - p.x) *
                       (1.0 - smoothstep(2.39, 2.959, abs(p.z)));
            density *= .571 + .798 * pulse + .574 * warp.z;
            float trough = abs(p.z) - 1.094 - .129 * age;
            vec3 scud = vec3((time - age) * 4.78, p.y * 4.51, abs(p.z) * 3.21);
            float powder = fb(tex, scud + warp * 1.117);
            float puff =
                bell((trough - .16 * warp.x) / (.145 + .137 * max(0., age))) *
                bell((p.y + .043 - .061 * age - .046 * warp.y) / (.08 + .142 * max(0., age)));
            puff *= smoothstep(.366, .749, powder) * smoothstep(-.06, .37, 2.11 - p.x) *
                    (1.0 - smoothstep(7., 12., -p.x));
            float a = 1.0 - exp(-ds * (density * (u.focus.w < 114.0 ? .274 : .688) + puff * .814));
            col += vec3(.211, .357, .551) * a * (1.0 - opacity);
            opacity += (1.0 - opacity) * a;
        }
    }
    vec2 k = boxInterval(cam, d, vec3(3.747, -7.0, -9.0), vec3(58.0, 12.0, 9.0), far);
    if (k.y > k.x) {
        float ds = (k.y - k.x) / 27.0;
        float flux = 0.0;
        for (float i = 0.0; i < 27.0; i++) {
            vec3 p = cam + d * (k.x + ds * (i + seed));
            vec3 wind = p + vec3(u.train.x + 1.63 * time, .36 * time, -.47 * time);
            float column = noise(tex, wind * vec3(.119, .231, .12));
            flux += ds * lampBeam(p) * (.221 + 1.414 * column);
        }
        col += vec3(1.0, .509, .129) * flux * (.072 - .061 * pow(saturate(-d.x), 7.));
    }
    vec3 bulb = vec3(3.866, 3.647, 0.0) - cam;
    float range = length(bulb);
    float theta = length(d - bulb / range);
    float st = saturate(.231 + .769 * abs(d.x));
    float haze = (.028 * exp(-theta * range * 1.43) + .084 * exp(-theta * range * 5.142)) * st;
    col += vec3(1.347, .661, .149) * haze;
    result=vec4(col,opacity);
    focusHint=focusDelta;
    #elif defined(SNOW)
    float width = max(.057, footprint.z);
    float x = footprint.x;
    float i = smoothstep(-1., 1., x + width) - smoothstep(-1., 1., x - width);
    float a = (1.0 - smoothstep(.014, 1., sq(footprint.y))) * i * (.667 / width);
    float disc = 1.0 - smoothstep(.021, 1., sq(footprint.xy));
    a = mix(disc, a, smoothstep(.084, .571, width)) * illumination.a;
    result = vec4(vec3(a * illumination.rgb), float(a));
    #elif defined(LENS)
    vec4 c = vec4(texelFetch(scene,ivec2(gl_FragCoord.xy),0));
    vec4 fog = vec4(texture(volume, screen));
    // Integrate along the shutter path, rejecting occluding surfaces.
    vec2 speed=texture(velocity,screen).rg;
    float span=length(speed*u.image.xy);
    if(span>.48) {
        vec3 sum=c.rgb;
        float weight=1.;
        float shift=hash(gl_FragCoord.xy)*.075;
        for(int j=0;j<12;j++){
            float a=(float(j)-5.95)/12.+shift;
            vec2 along=screen+speed*a;
            vec4 hit=texture(scene,along);
            float foreground=smoothstep(-.062,-.009,(hit.a-c.a)/max(c.a,.01));
            float w=foreground*(1.-.32*abs(a));
            sum+=hit.rgb*w;
            weight+=w;
        }
        c.rgb=sum/weight;
    }
    float ao = 0.0;
    if (c.w < 172.0) {
        float a = hash(gl_FragCoord.xy + 84.0 * u.fw.w * u.image.y) * 6.2832;
        float s = min(.371, c.w * .071), radius = clamp(s * u.eye.w * .46 / c.w, .003, .052);
        for (float j = 0.0; j < 16.0; j++) {
            vec2 d = vec2(cos(a) * u.rx.w, sin(a)) * radius * sq((j + .51) / 16.0);
            float h = c.w - float(texture(scene, screen + d).a);
            ao += smoothstep(.009, .142, h / s) * (1.0 - smoothstep(.337, 1.44, h / s));
            a += 2.39996;
        }
    }
    c.rgb *= exp(-.148 * ao * (1.0 - smoothstep(88., 172., c.w)));
    float coc = min(.028, u.focus.y * abs(1.0 - u.focus.x / max(.1, c.a)));
    float transfer = float(texture(depthHint, screen).r);
    // A translucent cloud and the landscape behind it occupy different
    // focal planes. Retain the original lens blur on the transmitted light.
    if (transfer < -.0003 && fog.a < .992) {
        float residual = sqrt(max(0., sq(coc) - sq(max(0., coc + transfer))));
        float angle = hash(gl_FragCoord.xy + 197.0 * u.fw.w * u.image.y) * 6.2832;
        vec3 transmitted = vec3(0.0);
        float total = 0.0;
        for (float j = 0.0; j < 14.0; j++) {
            vec2 offset = vec2(cos(angle) * u.rx.w, sin(angle)) * residual *
                            (.21 + 1.501 * sq((j + .36) / 14.));
            vec4 tap = vec4(texture(scene, screen + offset));
            float w = smoothstep(.77, .973, tap.a / c.a);
            transmitted += tap.rgb * w;
            total += w;
            angle += 2.39996;
        }
        c.rgb = mix(c.rgb, (transmitted + .254 * c.rgb) / (total + .254),
                    smoothstep(.0003, .001, -transfer));
    }
    c.rgb = c.rgb * (1.0 - fog.a) + fog.rgb;
    coc = clamp(coc + transfer, 0., .028);
    result = vec4(vec3(c.rgb * u.image.w), float(coc * u.image.w));
    #elif defined(BLUR)
    vec2 p = screen, h = .974 / vec2(textureSize(t, 0));
    vec4 c = texture(t, p) * .25;
    c += (texture(t, p + h) + texture(t, p - h) +
          texture(t, p + vec2(-h.x, h.y)) + texture(t, p + vec2(h.x, -h.y))) *
         .1875;
    result=c;
    #elif defined(GRADE)
    vec2 uv=vec2(screen.x,1.-screen.y);
    vec2 id=floor(uv*u.image.xy);
    vec4 v=texture(base,uv);
    vec3 r1 = vec3(texture(t1, uv).rgb), r2 = vec3(texture(t2, uv).rgb),
           r3 = vec3(texture(t3, uv).rgb);
    vec3 r4 = vec3(texture(t4, uv).rgb), r5 = vec3(texture(t5, uv).rgb),
           r6 = vec3(texture(t6, uv).rgb);
    float f = max(1.12, v.w * u.image.y);
    vec3 c = mix(v.xyz, r1, smoothstep(.41, 2.61, f));
    c = mix(c, r2, smoothstep(2.3, 5.72, f));
    c = mix(c, r3, smoothstep(5.1, 12.97, f));
    c = mix(c, r4, smoothstep(11.21, 27., f));
    vec3 bloom = .219 * r1 + .181 * r2 + .177 * r3 + .175 * r4 + .139 * r5 + .109 * r6;
    c = c * .94 + .162 * bloom + .065 * max(vec3(0.0), r5 - .38) + .097 * max(vec3(0.0), r6 - .35);
    float vignet = 1.0 - .729 * sq(uv - .5);
    c = filmic(c * u.focus.z * vignet * .755);
    c = pow(c, vec3(1.0 / 2.11));
    c = c * vec3(1.009, 1.0, .992) + vec3(.003, .007, .018);
    float grain = (hash(vec2(id) + u.focus.w * .187) - .5) * .013;
    result=vec4(saturate(c+grain),1.);
    #endif
#endif
}
