// Metres. X follows the line, Y is height over rail and Z is the camera side.
using P = simd_float3;
using Q = simd_float4;
const float PI = 3.14159265359f;
P X = {1, 0, 0}, Y = {0, 1, 0}, Z = {0, 0, 1}, O = {0, 0, 0};
Q ext(P x, float w = 0) {
    return {x.x, x.y, x.z, w};
}
float rand01(int n) {
    unsigned i = n;
    i = (i ^ (i >> 16)) * 0x7feb352d;
    i = (i ^ (i >> 15)) * 0x846ca68b;
    return (i ^ (i >> 16)) * (1.f / 4294967296.f);
}
unsigned seed = 238011;
float R() {
    return rand01(++seed);
}
struct Basis {
    P a = X, b = Y, c = Z;
    P operator*(P v) const { return a * v.x + b * v.y + c * v.z; }
};
Basis axial(P up) {
    P a = simd_normalize(simd_cross(up, abs(up.z) < .9f ? Z : X));
    return {a, up, simd_cross(a, up)};
}
Basis rotateZ(float t) {
    return {cosf(t) * X + sinf(t) * Y, cosf(t) * Y - sinf(t) * X, Z};
}
Basis rotateX(float t) {
    return {X, cosf(t) * Y + sinf(t) * Z, cosf(t) * Z - sinf(t) * Y};
}
struct Vertex {
    struct Packed {
        float x, y, z;
    } p, n;
    unsigned short material, part;
    float tint;
};
enum Surface {
    Iron,
    Blue,
    Steel,
    Silver,
    Red,
    Gold,
    Coal,
    Brass,
    Tire,
    Green,
    Wood,
    Black,
    Glass,
    Lit,
    Headlamp,
    Port,
    Snow,
    Stone,
    Darkstone,
    Track,
    Gravel,
    Fir,
    Bark,
    Rock,
    Velvet,
    Dim,
    Polished,
    White,
    Light,
    Maroon,
    Redlamp,
    Forging,
    Bearing,
    Sash,
    CarWall,
    Mohair,
    Linen,
    Lantern,
    Rack,
    Cord,
    CutGlass,
    Tread,
    Pilot,
    Buffer,
    Lagging,
    Curtain,
    Shade
};
// Most batches can reuse the same linear storage. Glazing accumulates
// independently until all the carriages have been built.
template<class T> struct Stream {
    T *p; unsigned n,cap;
    T& operator[](unsigned i){return p[i];}
    unsigned size(){return n;}
    void push_back(T v){if(n>=cap)__builtin_trap();p[n++]=v;}
    T *end(){return p+n;}
    void insert(T*,initializer_list<T> list){for(auto v:list)push_back(v);}
};
Vertex pool[655360],windows[8192];
unsigned elements[2621440],panes[16384];
struct Batch {
    unsigned id;
    Stream<Vertex> vert;
    Stream<unsigned> tri;
    void submit(){
      if(vert.n) upload(id,vert.p,vert.n,tri.p,tri.n);
      vert.n=tri.n=0;
    }
};
#define MESH(ID) {ID,{pool,0,655360},{elements,0,2621440}}
Batch engine=MESH(0),carriages=MESH(1),track=MESH(2),bridge=MESH(3),
 nearhill=MESH(4),mountains=MESH(5),woods=MESH(6),
 glazing={7,{windows,0,8192},{panes,0,16384}};
Batch *b = &engine;
int bone = 1;
float tint = 1;
int point(P p, P n, int m) {
    b->vert.push_back(
        {{p.x, p.y, p.z}, {n.x, n.y, n.z}, (unsigned short)m, (unsigned short)bone, tint});
    return (int)b->vert.size() - 1;
}
void face(int i, int j, int k, int l) {
    auto &s = b->tri;
    s.push_back(i);
    s.push_back(j);
    s.push_back(k);
    s.push_back(k);
    s.push_back(l);
    s.push_back(i);
}
void quad(P a, P c, P d, P e, P n, int m) {
    int i = point(a, n, m);
    point(c, n, m);
    point(d, n, m);
    point(e, n, m);
    face(i, i + 1, i + 2, i + 3);
}
void box(P p, P size, int m, Basis f = {}, float bev = 0) {
    // Chamfered edges retain the last narrow reflections as the light turns.
    P q[3] = {f.a, f.b, f.c};
    P r = size * .5f;
    float h = std::min(bev, .9f * simd_reduce_min(r));
    r -= h;
    for (int k = 0; k < 3; k++) {
        int i = (k + 1) % 3, j = (k + 2) % 3;
        P u = q[i] * r[i], v = q[j] * r[j], w = q[k] * r[k];
        for (float s : {-1.f, 1.f}) {
            P n = q[k] * s, o = p + n * (r[k] + h);
            quad(o - u - v, o + u - v, o + u + v, o - u + v, n, m);
            if (h > 0)
                for (float z : {-1.f, 1.f}) {
                    P a = q[i] * s, c = q[j] * z, pa = p + s * u + z * v;
                    quad(pa - w + a * h, pa + w + a * h, pa + w + c * h, pa - w + c * h,
                         (a + c) * .707107f, m);
                    if (k == 2)
                        for (float t : {-1.f, 1.f}) {
                            P d = q[k] * t, co = pa + t * w;
                            int j0 = point(co + h * a, (a + c + d) * .57735f, m);
                            point(co + h * c, (a + c + d) * .57735f, m);
                            point(co + h * d, (a + c + d) * .57735f, m);
                            b->tri.insert(b->tri.end(),
                                          {unsigned(j0), unsigned(j0 + 1), unsigned(j0 + 2)});
                        }
                }
        }
    }
}
void bar(P a, P c, float w, float d, int m, float bevel = 0) {
    box((a + c) * .5f, P{w, simd_length(c - a), d}, m, axial(simd_normalize(c - a)), bevel);
}
// Surface of revolution. Each knot has axial and radial coordinates.
using Knot = pair<float, float>;
void turn(P p, P axis, initializer_list<Knot> path, int m, int n = 32, float start = 0,
          float arc = 2 * PI) {
    if(n>12)n=(n*7/10+1)&~1;
    Basis f = axial(axis);
    int last = -1;
    for (auto k : path) {
        if (last >= 0) {
            auto a = path.begin()[last];
            float dx = k.first - a.first, dr = k.second - a.second;
            int base = b->vert.size();
            for (int j = 0; j <= n; j++) {
                float t = start + arc * j / n;
                P r = f.a * cosf(t) + f.c * sinf(t);
                P normal = simd_normalize(r * dx - axis * dr);
                point(p + a.first * axis + a.second * r, normal, m);
                point(p + k.first * axis + k.second * r, normal, m);
                if (j) {
                    int i = base + 2 * j;
                    face(i - 2, i - 1, i + 1, i);
                }
            }
        }
        last++;
    }
}
void drum(P p, P axis, float radius, float len, int m, int n = 32, float bevel = 0) {
    float r = radius, w = len * .5f, h = bevel;
    if (h > 0)
        turn(p, axis, {{-w, 0}, {-w, r - h}, {-w + h, r}, {w - h, r}, {w, r - h}, {w, 0}}, m, n);
    else
        turn(p, axis, {{-w, 0}, {-w, r}, {w, r}, {w, 0}}, m, n);
}
void ring(P p, P axis, float r, float inner, float len, int m, int n = 64, float h = .005) {
    float w = len * .5f;
    turn(p, axis,
         {{-w, inner + h},
          {-w, r - h},
          {-w + h, r},
          {w - h, r},
          {w, r - h},
          {w, inner + h},
          {w - h, inner},
          {-w + h, inner},
          {-w, inner + h}},
         m, n);
}
void pipe3(P a, P c, float r, int m, int n = 10) {
    float h = simd_length(c - a);
    turn(a, (c - a) / h, {{0, r}, {h, r}}, m, n);
}
void stud(P p, P axis, float r, int m = Iron, int n = 12) {
    turn(p, axis, {{-.1f * r, r}, {r * .33f, r}, {r * .64f, r * .7f}, {r * .8f, 0}}, m, n);
}
void nut(P p, P axis, float r, int m = Steel) {
    drum(p, axis, r, r * .69f, m, 6, r * .10f);
    drum(p + axis * r * .45f, axis, r * .56f, r * .35f, Iron, 10, r * .08f);
}
void bolts(P p, P axis, float r, int count, float rad, int m = Iron) {
    Basis f = axial(axis);
    for (int j = 0; j < count; j++) {
        float a = j * 2 * PI / count;
        stud(p + r * (f.a * cosf(a) + f.c * sinf(a)), axis, rad, m);
    }
}
void hoop(P p, P axis, float radius, float tube, int m, int steps = 72, int sides = 8) {
    Basis f = axial(axis);
    int base = b->vert.size();
    for (int i = 0; i <= steps; i++) {
        float a = 2 * PI * i / steps;
        P n = f.a * cosf(a) + f.c * sinf(a);
        for (int j = 0; j < sides; j++) {
            float e = 2 * PI * j / sides;
            P normal = n * cosf(e) + axis * sinf(e);
            point(p + n * radius + tube * normal, normal, m);
            if (i) {
                int k = base + i * sides + j, l = base + i * sides + (j + 1) % sides;
                face(k, l, l - sides, k - sides);
            }
        }
    }
}
constexpr float radius = .82f, ecc = .318f, wheelbase = 1.79f, rodlen = 3.47f;

// Drop-forged I sections, with webs recessed behind the rubbed shoulders.
// Width expands into the bosses, tapering towards the smaller crosshead.
void forged(P origin, float len, float depth, float height, float s, bool mainRod) {
    const float profile[][2] = {{1, -.78},   {1, .78},    {.93, 1},    {.71, 1},
                                {.61, .85},  {.54, .53},  {.41, .431}, {-.41, .431},
                                {-.54, .53}, {-.61, .85}, {-.71, 1},   {-.93, 1},
                                {-1, .78},   {-1, -.78},  {-.93, -1},  {.93, -1}};
    for (int j = 0; j < 16; j++) {
        float y1 = profile[j][0], z1 = profile[j][1], y2 = profile[(j + 1) % 16][0],
              z2 = profile[(j + 1) % 16][1];
        int mat = j == 6 ? Iron : (j == 1 || j == 11 || j == 3 || j == 9) ? Steel : Forging;
        for (int i = 0; i <= 22; i++) {
            float t = i / 22.f;
            float h = height * (1.f + .63f * powf(1 - t, 13.f) + .37f * powf(t, 12.f) -
                                (mainRod ? .145f : 0) * t);
            P p = origin + X * len * t;
            P n = simd_normalize(P{0, depth * (z2 - z1), s * h * (y1 - y2)});
            int k = point(p + P{0, h * y1, z1 * depth * s}, n, mat);
            point(p + P{0, h * y2, z2 * depth * s}, n, mat);
            if (i) face(k - 2, k - 1, k + 1, k);
        }
    }
}
void locknut(P p, P out, float r) {
    ring(p, out, r * 1.22f, r * .739f, r * .19f, Bearing, 48, .002);
    drum(p + out * r * .316f, out, r, r * .539f, Steel, 6, r * .065f);
    drum(p + out * r * .568f, out, r * .637f, r * .406f, Iron, 48, .002);
    // Retaining split pin and fold-over tails.
    P u = simd_normalize(.539f * X + Y), t = simd_cross(u, out), a = p + out * r * .652f;
    hoop(a + r * .749f * u, out, r * .178f, r * .037f, Steel, 22);
    for (float z : {-1.f, 1.f}) {
        P p1 = a - u * r * .68f + t * z * r * .051f;
        pipe3(p1, a + u * r * .625f + t * z * r * .049f, r * .042f, Bearing);
        pipe3(p1, p1 + t * r * z * .127f - u * r * .326f, r * .042f, Bearing);
    }
}
void wick(P pivot, float h, P out) {
    P a = pivot + Y * h;
    box(a, P{.096, .054, .086}, Forging, {}, .011);
    drum(a + Y * .032f, Y, .037, .026, Iron, 20, .003);
    drum(a + Y * .049f, Y, .039, .017, Brass, 24, .004);
    drum(a + Y * .059f, Y, .022, .012, Iron, 6, .003);
    stud(a + out * .044f, out, .011, Brass);
}
P aux[26];
int auxCount = 0;
void drivers() {
    // Two trains of crank pins, quartered on the common axles.
    for (int i = 0; i < 3; i++) {
        float x = -wheelbase * i;
        bone = 1;
        drum(P{x, .82, 0}, Z, .14, 1.6, Iron);
        for (int k = 0; k < 2; k++) {
            float s = k ? -1 : 1;
            P out = s * Z;
            P c = P{x, radius, .776f * s};
            bone = 2 + 6 * k + i;
            // In the rotating bone, all measurements are from axle centre.
            ring(O, out, .82, .745, .132, Tire, 244, .006);
            ring(out * .066f, out, .789f, .781f, .0036f, Iron, 192, .0009f);
            ring(out * .066f, out, .758f, .747f, .0047f, Black, 192, .0013f);
            ring(-out * .071f, out, .854, .766, .024, Steel, 156, .006);
            ring(O, out, .752, .66, .119, Red, 128, .014);
            ring(out * .06f, out, .722, .697, .013, Red, 128, .003);
            drum(O, out, .208, .171, Red, 64, .019);
            drum(out * .093f, out, .144, .05, Steel, 56, .011);
            ring(out * .122f, out, .115, .078, .019, Iron, 48);
            drum(out * .129f, out, .075, .03, Bearing, 72, .005);
            ring(out * .144f, out, .046f, .038f, .0036f, Iron, 56, .0013f);
            drum(out * .145f, out, .016f, .003, Black, 24);
            for (int j = 0; j < 5; j++) {
                float a = 2 * PI * j / 5.f;
                nut((cosf(a) * X + sinf(a) * Y) * .097f + .136f * out, out, .014f, Steel);
            }
            for (int j = 0; j < 16; j++) {
                float a = j * PI / 8;
                P u = X * cosf(a) + Y * sinf(a);
                box(u * .42f, P{.558, .063, .096}, Red, rotateZ(a), .017);
                box(u * .626f, P{.091, .097, .108}, Red, rotateZ(a), .018);
                stud(u * .687f + out * .057f, out, .014, Red);
            }
            // Counterweights sit opposite the rod journal.
            float alpha = i == 1 ? .91 : .75;
            turn(O, out,
                 {{-.062, .492},
                  {-.067, .507},
                  {-.067, .674},
                  {.068, .674},
                  {.068, .507},
                  {.057, .492},
                  {-.062, .492}},
                 Red, 80, -.5f * PI - alpha, alpha * 2);
            for (int side : {-1, 1}) {
                // Local polar coordinate on ±Z has its zero along Y.
                P u = -cosf(alpha) * X + float(side) * sinf(alpha) * Y;
                P n = sinf(alpha) * X + float(side) * cosf(alpha) * Y;
                quad(.492f * u - .062f * out, .674f * u - .062f * out, .674f * u + .068f * out,
                     .492f * u + .068f * out, n, Red);
            }
            for (int j = 0; j < 8; j++) {
                float a = PI - alpha + 2 * alpha * (j + .5f) / 8;
                stud((X * cosf(a) + Y * sinf(a)) * .608f + out * .067f, out, .021, Iron);
            }
            P pin = X * ecc;
            box(X * .24f, P{.30, .216, .144}, Red, {}, .023);
            drum(pin, out, .147, .184, Red, 36, .009);
            drum(pin + out * .10f, out, .12, .08, Black, 48, .007);
            drum(pin + out * .178f, out, .087, .168, Steel, 36, .008);
            bone = 5 + 6 * k;
            float a = x;
            P pivot = {a, 0, 0};
            drum(pivot, out, .152, .105, Steel, 64, .013);
            ring(pivot + out * .055f, out, .123, .082, .022, Brass, 52);
            drum(pivot + out * .074f, out, .079, .04, Polished, 40, .005);
            if (i != 1)
                locknut(pivot + out * .096f, out, .061);
            else
                drum(pivot + out * .134f, out, .084, .141, Bearing, 48, .009);

            wick(pivot, .153f, out);
            if (i < 2) {
                forged(pivot - X * 1.693f, 1.596f, .041f, .065f, s, false);
                for (float d : {.18f, 1.61f}) {
                    box(pivot - X * d, P{.065, .149, .102}, Steel, {}, .008);
                    nut(pivot - X * d + out * .055f, out, .026);
                }
            }
            bone = 1;
            for (float d : {-.75f, .75f}) {
                P shoe = c + X * d + Y * .438f;
                bar(shoe, shoe + Y * .48f, .088, .082, Iron, .012);
                box(shoe, P{.071, .257, .134}, Black, rotateZ(d > 0 ? .52 : -.52), .01);
                nut(shoe + out * .071f, out, .04);
            }
        }
    }
    for (int k = 0; k < 2; k++) {
        float s = k ? -1 : 1;
        P out = Z * s;
        bone = 6 + 6 * k;
        // Connecting rod from the middle crankpin to a guided crosshead.
        drum(O, out, .193, .113, Forging, 88, .012);
        wick(O, .193f, out);
        ring(out * .056f, out, .166f, .151f, .006f, Black, 80, .002f);
        ring(out * .061f, out, .153f, .131f, .016f, Bearing, 80, .003f);
        ring(out * .062f, out, .143, .097, .03, Brass, 64);
        drum(out * .08f, out, .095, .04, Steel, 36, .005);
        locknut(out * .107f, out, .082f);
        forged(X * .125f, 3.287f, .047f, .082f, s, true);
        for (float x : {.23f, 3.21f}) {
            box(X * x, P{.081, .24, .14}, Steel, {}, .011);
            for (float y : {-.077f, .077f}) nut(X * x + Y * y + out * .075f, out, .028);
        }
        drum(X * rodlen, out, .119, .129, Polished, 48, .01);
        locknut(X * rodlen + out * .069f, out, .061f);
        for (float f : {.23f, 3.21f}) {
            drum(X * f, Y, .021, .281, Iron, 20);
            for (float d : {-1.f, 1.f}) nut(X * f + d * Y * .121f, Y * d, .029f, Steel);
        }
        bone = 7 + 6 * k;
        box(O, P{.394, .292, .211}, Steel, {}, .026);
        drum(X * .586f, X, .067, 1.24, Silver);
        for (float y : {-.16f, .16f}) box(Y * y, P{.478, .053, .222}, Iron, {}, .009);
        bone = 1;
        for (float y : {.596f, 1.044f})
            box(P{1.781f, y, .995f * s}, P{1.37, .074, .191}, Steel, {}, .01);
        P c = {2.888, .82f, s * .979f};
        drum(c, X, .372, 1.078, Blue, 64, .029);
        for (float d : {-.532f, .532f}) {
            P end = c + X * d, axis = X * copysignf(1, d);
            drum(end, X, .399, .102, Iron, 64, .011);
            drum(end + axis * .069f, X, .31, .056, Steel, 64, .017);
            bolts(end + axis * .048f, axis, .353, 16, .029, Steel);
            drum(end + axis * .113f, X, .117, .119, Iron, 32, .016);
        }
        drum(c + Y * .472f, X, .165, .982, Iron, 44, .014);
        for (int i = 0; i < 3; i++) ring(c + (i - 1) * .33f * X, X, .381, .368, .044, Steel);
    }
}
void smallWheel(float x, float rad) {
    int saved = bone;
    bone = 14 + auxCount;
    aux[auxCount++] = P{x, rad, 0};
    drum(O, Z, .091, 1.71, Black, 12);
    for (float s : {-1.f, 1.f}) {
        P c = Z * s * .768f;
        drum(c, Z, rad - .028f, .116, Iron, 56);
        ring(c, Z, rad, rad - .048f, .144, Tire, 64, .005);
        drum(c + Z * s * .076f, Z, rad * .371f, .079, Steel, 34, .011);
        bolts(c + Z * s * .053f, Z, rad * .683f, 8, .024f, Black);
    }
    bone = saved;
}
void bogie(float x, float rad = .452) {
    for (float d : {-1.04f, 1.04f}) smallWheel(x + d, rad);
    for (float s : {-1.f, 1.f}) {
        P c = {x, rad, s * .982f};
        box(c + Y * .13f, P{3.1, .185, .133}, Iron);
        box(c + Y * .37f, P{3.06, .102, .155}, Black);
        for (float d : {-1.04f, 1.04f}) {
            box(c + X * d, P{.38, .369, .268}, Blue, {}, .042);
            drum(c + X * d + Z * s * .144f, Z, .124, .081, Steel, 12);
        }
        for (float d : {-.45f, 0.f, .45f}) {
            drum(c + X * d + Y * .244f, Y, .14, .306, Black, 8);
            for (int k = 0; k < 5; k++)
                drum(c + X * d + Y * (.14f + .052f * k), Y, .147, .031, Iron, 8);
        }
    }
}
// A wind-carved lip. Each strip tapers into the surface carrying it.
void deposit(P origin, P along, float length, float breadth, float depth, int seed, int m = Snow) {
    P across = simd_cross(along, Y);
    int strips = clamp(int(length / .042f), 9, 240);
    for (int j = 0; j <= strips; j++) {
        float a = j / (float)strips;
        float x = (a - .5f) * length;
        float relief = .568f + .22f * rand01(seed + j * 79) + .214f * sinf(x * 5.3f + seed) +
                       .172f * cosf(x * 8.755f + seed * .314f);
        float scale = powf(max(.0f, sinf(PI * a)), .36f);
        for (int i = 0; i < 7; i++) {
            float t = (i - 3) / 3.f;
            float z = t * scale * breadth * (.84f + .291f * rand01(seed + j * 21 + i));
            float d = scale * depth * relief * sqrtf(max(.0f, 1.f - t * t)) - .005f;
            int k = point(origin + along * x + Y * d + across * z,
                          simd_normalize(across * t + Y * (1.12f - t * t)), m);
            if (i && j) face(k, k - 1, k - 8, k - 7);
        }
    }
}
void lantern(P c, float r, P axis, int lens) {
    turn(c, axis,
         {{-r * .901f, 0},
          {-r * .798f, .611f * r},
          {-.481f * r, .951f * r},
          {.521f * r, r},
          {.693f * r, 1.039f * r},
          {.74f * r, 0}},
         Blue, 64);
    ring(c + axis * (r * .611f), axis, 1.072f * r, .911f * r, .142f * r, Steel, 64, .007);
    ring(c + axis * (r * .747f), axis, 1.024f * r, .804f * r, .158f * r, Brass, 64, .006);
    hoop(c + axis * (.833f * r), axis, .922f * r, r * .032f, Steel, 64, 6);
    ring(c + axis * (.846f * r), axis, .876f * r, .821f * r, .057f * r, Iron, 64, .003);
    turn(c, axis,
         {{.779f * r, .844f * r},
          {.818f * r, .757f * r},
          {.894f * r, .49f * r},
          {.926f * r, .24f * r},
          {.937f * r, 0}},
         lens, 80);
    bolts(c + axis * .842f * r, axis, .97f * r, 12, .047f * r, Iron);
    box(c - Y * r, P{r * .789f, r * .685f, r * .844f}, Iron, {}, .015);
    box(c + .161f * Y * (r / .147f), P{r * .691f, .112f * r, .29f * r}, Black, {}, .008);
    if (lens == Headlamp) {
        // Hinged rim with a latching toggle, brow and lead in conduit.
        turn(c, X, {{.116, .319}, {.273, .332}, {.287, .329}, {.276, .32}, {.13, .305}}, Iron, 53,
             PI - 1.17f, 2.34f);
        drum(c + .241f * X + .295f * Z, Y, .029, .168, Iron, 26, .005);
        ring(c + .241f * X + .295f * Z, Y, .033, .028, .069, Steel, 24, .002f);
        box(c + .256f * X - .302f * Z, P{.108, .038, .052}, Steel, {}, .009);
        nut(c + .311f * X - .301f * Z, X, .024, Brass);
        for (float s : {-1.f, 1.f}) {
            box(c + Z * s * r * .986f, P{.18, .151, .069}, Iron, {}, .022);
            nut(c + Z * s * (r + .04f), Z * s, .042, Steel);
        }
    }
}
void buffer(P c, P axis) {
    box(c, P{.24, .284, .304}, Iron, {}, .026);
    drum(c + axis * .226f, axis, .112, .368, Black, 24, .012);
    ring(c + axis * .188f, axis, .158, .117, .281, Iron, 40, .012);
    for (int i = 0; i < 4; i++) {
        P d = Y * float(i % 2 * 2 - 1) + Z * float((i / 2) * 2 - 1);
        nut(c + axis * .133f + d * .118f, axis, .028f, Steel);
    }
    turn(c, axis,
         {{.327, .102},
          {.362, .161},
          {.368, .192},
          {.372, .214},
          {.409, .219},
          {.417, .212},
          {.425, .144},
          {.434, .073},
          {.437, 0}},
         Buffer, 80);
    hoop(c + axis * .333f, axis, .14f, .017f, Iron, 48);
}
void ladder(P p, int steps) {
    for (float x : {-.264f, .264f})
        box(p + X * x + Y * (.157f * steps), P{.043f, .314f * steps, .059}, Iron);
    for (int j = 0; j < steps; j++) box(p + Y * (j * .314f), P{.574, .036, .155}, Steel);
}
void locomotive() {
    drivers();
    bone = 1;
    // Frame, bracing and polished rails below the barrel
    box(P{-2, 1.279, 0}, P{11.96, .637, 1.27}, Black);
    box(P{-1.978, 1.756, 0}, P{11.66, .145, 2.55}, Iron, {}, .018);
    smallWheel(1.724, .263);
    for (float s : {-1.f, 1.f}) {
        box(P{1.725, .304, s * .901f}, P{.461, .227, .132}, Iron, {}, .024);
        drum(P{1.725, .263, s * .98f}, Z, .099, .076, Steel, 24, .012);
        bar(P{1.725, .328, s * .589f}, P{2.69, 1.202, s * .589f}, .143, .169, Iron);
    }
    smallWheel(-5.96, .563);
    for (float s : {-1.f, 1.f}) {
        P v = Z * s;
        box(P{-1.996, 1.818, s * 1.261f}, P{11.63, .038, .065}, Steel);
        box(P{-2, 1.689, s * 1.256f}, P{11.59, .045, .049}, Red);
        box(P{-2, 1.514, s * .613f}, P{11.41, .21, .118}, Blue);
        for (int j = 0; j < 67; j++) stud(P{3.72f - j * .173f, 1.748, 1.279f * s}, v, .019, Steel);
        for (float x : {-6.93f, -5.61f, -4.58f, -3.01f, -1.19f, .741f, 1.966f, 3.351f}) {
            bar(P{x, 1.311, s * .587f}, P{x, 1.699, s * 1.173f}, .121, .14, Blue, .011);
        }
        for (float x : {-4.522f, -3.8f, -2.2f, -.4f}) {
            drum(P{x, 1.394, .612f * s}, X, .079, .65, Black, 20);
            for (int i = 0; i < 7; i++)
                box(P{x, 1.406f + i * .027f, .607f * s}, P{.84f - i * .059f, .023, .123}, Iron);
        }
        ladder(P{-7.21, .35, s * 1.306f}, 5);
        ladder(P{3.541, .69, s * 1.289f}, 3);
    }
    // Firebox, jacket and smokebox
    box(P{-4.43, 2.36, 0}, P{1.91, 1.15, 1.848}, Blue, {}, .112);
    drum(P{-.951, 2.656, 0}, X, .984, 8.537, Lagging, 112, .038);
    for (int j = 0; j < 7; j++) {
        float x = -4.57f + 1.073f * j;
        ring(P{x, 2.656, 0}, X, 1.012, .969, .069, Blue, 96);
        if (j == 0 || j == 6) ring(P{x, 2.656, 0}, X, 1.016, .995, .017, Gold, 96, .003);
    }
    drum(P{2.613, 2.656, 0}, X, 1.007, 1.688, Blue, 112, .021);
    for (float x : {1.86f, 3.368f}) {
        ring(P{x, 2.656, 0}, X, 1.034, .998, .105, Iron, 96);
        for (int j = 0; j < 52; j++) {
            P n = Y * cosf(2 * PI * j / 52) + Z * sinf(2 * PI * j / 52);
            stud(P{x, 2.656, 0} + n * 1.03f, n, .021, Steel);
        }
    }
    P door = {3.487, 2.656, 0};
    drum(door, X, .995, .147, Blue, 96, .037);
    bolts(door + X * .072f, X, .925, 44, .034, Steel);
    ring(door + X * .076f, X, .855, .795, .083, Steel, 96, .012);
    turn(door, X, {{.076, .807}, {.143, .765}, {.189, .64}, {.241, .424}, {.269, .19}, {.273, 0}},
         Iron, 96);
    for (float y : {-.389f, .389f}) {
        box(door + P{.228f, y, .422f}, P{.085, .082, .923}, Blue, {}, .014);
        drum(door + P{.205f, y, .842f}, Y, .073, .233, Steel, 16, .009);
        for (float z : {.176f, .55f, .697f}) nut(door + P{.291f, y, z}, X, .036);
    }
    for (int j = 0; j < 10; j++) {
        float a = 2 * PI * j / 10;
        P u = Y * cosf(a) + Z * sinf(a);
        box(door + u * .786f + X * .17f, P{.119, .2, .078}, Steel, rotateX(a), .013);
        nut(door + u * .83f + X * .239f, X, .038);
    }
    drum(door + X * .31f, X, .081, .18, Brass, 32, .011);
    hoop(door + X * .408f, X, .297, .024, Steel);
    for (int i = 0; i < 6; i++) {
        float a = PI * i / 3;
        pipe3(door + X * .407f, door + X * .407f + .29f * (Y * cosf(a) + Z * sinf(a)), .019, Steel);
    }
    nut(door + X * .429f, X, .079, Brass);
    for (int i = 0; i < 6; i++) {
        float x = -4.032f + i * 1.073f;
        for (float s : {-1.f, 1.f}) {
            float angle = 1.644f;
            P n = Y * cosf(angle) + Z * s * sinf(angle);
            box(P{x, 2.656f, 0} + n * .986f, P{1.014, .049, .012}, Blue,
                rotateX(s * angle - PI * .5f), .003f);
            for (int j = 0; j < 9; j++)
                stud(P{x - .448f + j * .112f, 2.656f, 0} + n * .993f, n, .011, Iron);
        }
    }
    // Flared stack, steam dome and sand boxes
    P funnel = {2.47, 3.592, 0};
    turn(funnel, Y,
         {{-.103, .575},
          {.05, .506},
          {.089, .444},
          {.117, .328},
          {.222, .269},
          {.64, .327},
          {.793, .397},
          {.824, .398},
          {.824, .312},
          {.32, .249}},
         Blue, 72);
    ring(funnel + Y * .81f, Y, .412, .301, .106, Iron, 64, .014);
    ring(funnel + Y * .684f, Y, .359, .31, .038, Brass, 64);
    for (float x : {-.38f, -2.825f}) {
        P c = {x, 3.58, 0};
        turn(c, Y,
             {{-.1, .586},
              {.062, .508},
              {.104, .431},
              {.159, .399},
              {.416, .399},
              {.483, .372},
              {.543, .274},
              {.577, .134},
              {.581, 0}},
             Green, 64);
        ring(c + Y * .413f, Y, .405, .349, .037, Brass, 64, .006);
        bolts(c + Y * .081f, Y, .458, 16, .022, Steel);
    }
    for (float z : {-.48f, -.17f, .17f, .48f}) {
        drum(P{-3.884, 3.8, z}, Y, .082, .603, Brass, 24, .015);
        drum(P{-3.884, 3.77, z}, Y, .12, .107, Gold, 24, .012);
    }
    for (float s : {-1.f, 1.f}) {
        P out = s * Z;
        for (int j = 0; j < 3; j++) {
            float y = 2.03f + j * .109f;
            pipe3(P{-5.0f, y, s * .976f}, P{2.87f, y, s * .976f}, j == 2 ? .024 : .037,
                  j == 2 ? Brass : Black);
            for (int k = 0; k < 13; k++)
                drum(P{-4.43f + .59f * k, y, s * .976f}, X, .047, .059, Steel, 10);
        }
        pipe3(P{-5.34, 2.871, s * 1.125f}, P{3.542, 2.871, s * 1.125f}, .032, Silver);
        for (int j = 0; j < 12; j++) {
            float x = -4.764f + .742f * j;
            drum(P{x, 2.871, s * 1.024f}, Z, .029, .217, Steel, 10);
            stud(P{x, 2.871, s * 1.123f}, out, .05, Steel);
        }
        pipe3(P{3.532, 2.871, s * 1.125f}, P{3.532, 1.81, s * 1.125f}, .033, Steel);
        for (float x : {-.42f, -2.733f}) {
            for (int j = 0; j < 17; j++) {
                float a = .321f + j * .101f, beta = a + .101f;
                auto pt = [&](float ang) {
                    return P{x, 2.656, 0} + 1.044f * (out * sinf(ang) + Y * cosf(ang));
                };
                pipe3(pt(a), pt(beta), .033, Brass);
            }
            pipe3(P{x, 2.198, s * .946f}, P{x - .371f, 1.712, s * 1.087f}, .031, Brass);
        }
        drum(P{1.238, 2.242, s * 1.066f}, Y, .189, .813, Iron, 24, .02);
        for (int j = 0; j < 9; j++)
            drum(P{1.238, 2.062f + j * .06f, s * 1.066f}, Y, .215, .028, Steel, 24);
    }
    // Pilot, drawgear, lamps
    box(P{3.718, 1.391, 0}, P{.322, .414, 2.712}, Pilot, {}, .029);
    box(P{3.908, 1.192, 0}, P{.081, .043, 2.692}, Iron);
    for (int i = 0; i < 25; i++) stud(P{3.884f, 1.39f, -1.301f + i * .1082f}, X, .027, Iron);
    for (float s : {-1.f, 1.f}) {
        buffer(P{3.945, 1.36, s * .879f}, X);
        lantern(P{3.723, 2.019, s * 1.034f}, .149, X, Port);
        bar(P{3.684, .607, s * 1.335f}, P{4.202, .607, 0}, .363, .145, Iron, .027);
        for (int i = 0; i < 8; i++) {
            float a = i / 8.f;
            bar(P{3.711, 1.206, s * 1.309f * a}, P{4.209f - .522f * a, .506, s * 1.309f * a}, .087,
                .072, Blue, .012);
        }
    }
    // Central coupling and suspended chain
    box(P{3.936, 1.378, 0}, P{.188, .27, .29}, Black, {}, .021);
    drum(P{4.079, 1.333, 0}, X, .096, .288, Iron, 20);
    for (int a = 0; a < 4; a++)
        hoop(P{4.205f - .013f * a, 1.247f - .107f * a, 0}, a % 2 ? X : Z, .081, .024, Steel, 18, 6);
    for (float s : {-1.f, 1.f}) {
        P a = P{3.854, 1.588, .43f * s};
        pipe3(a, a + .19f * X, .044, Steel);
        for (int i = 0; i < 16; i++) {
            auto hose = [&](int j) {
                float t = j / 16.f;
                return a +
                       P{.192f + .18f * sinf(t * PI), -.883f * t, .329f * s * sinf(t * PI * .46f)};
            };
            pipe3(hose(i), hose(i + 1), .041, Black);
        }
    }

    lantern(P{3.593, 3.647, 0}, .307, X, Headlamp);
    // Instrument lead drops down the door casing, out of the way of the hinges.
    for (int j = 0; j < 30; j++) {
        auto path = [](float t) {
            return P{3.526f + .038f * cosf(t * 6.1f), 2.654f + .973f * cosf(t * 2.614f),
                     -.992f * sinf(t * 2.614f)};
        };
        pipe3(path(j / 30.f), path((j + 1) / 30.f), .021f, Black, 12);
        if (j % 6 == 1) drum(path(j / 30.f), X, .041f, .093f, Steel, 14, .008f);
    }
    // Anchoring studs, split hinges, a working handle on the dog wheel.
    for (float y : {-.389f, .389f}) {
        ring(door + P{.205f, y, .842f}, Y, .081, .064, .058, Iron, 24);
        for (float a : {-.122f, .122f})
            drum(door + P{.205f, y + a, .842f}, Y, .042, .023, Steel, 12, .003);
    }
    P wheel = door + P{.407, -.211, -.21};
    drum(wheel + X * .067f, X, .021, .146, Steel, 24, .006);
    drum(wheel + X * .103f, X, .029, .098, Black, 24, .007);
    for (float s : {-1.f, 1.f}) {
        // Railings on the pilot, valve bodies on the brake hoses.
        P root = P{3.906f, 1.432f, 1.18f * s};
        for (float y : {-.119f, .119f}) nut(root + Y * y, X, .029f);
        for (float y : {-.074f, .074f}) nut(P{3.903f, 1.376f + y, s * .268f}, X, .025f);
        for (int i = 0; i < 5; i++) {
            P a = P{4.064f, 1.549f, .446f * s}, z = P{.18f, -.322f, .116f * s};
            drum(a + z * (i * .069f), simd_normalize(z), .053, .013, Steel, 12);
        }
        P a = P{4.046f, .697f, s * .757f};
        drum(a, Y, .063, .129, Iron, 10, .01);
        nut(a - Y * .074f, -Y, .043f, Brass);
        // Wet deposits collect behind the lip and along the pilot.
        for (int j = 0; j < 8; j++) {
            int g = j * 594 + int(s) * 291;
            float z = .146f + .158f * j;
            if (rand01(g + 3) < .33f) continue;
            deposit(P{4.199f - .392f * z, .787f, s * z}, Z, .119f + .199f * rand01(g), .086f,
                    .087f * rand01(g + 1), g);
        }
        deposit(P{3.818f, 1.811f, s * 1.064f}, Z, .419f, .087f, .119f, s < 0 ? 716 : 48);
        deposit(P{4.312f, 1.559f, s * .879f}, Z, s < 0 ? .199f : .237f, .043f, s < 0 ? .039f : .073f,
                s < 0 ? 215 : 46);
    }
    for (int j = 0; j < 29; j++) {
        float z = rand01(4483 + j * 8) * 2.633f - 1.321f;
        if (fabsf(z) < .424f) continue;
        float h = .052f + rand01(j * 24 + 82) * .213f;
        turn(P{3.83f, 1.69f, z}, Y, {{-h, .001f}, {-h * .32f, .012f}, {.02f, .019f}}, Snow, 7);
    }
    deposit(P{3.763f, 3.972f, -.038f}, Z, .346f, .094, .047f, 88);
    // Cab
    box(P{-6.228, 2.11, 0}, P{2.909, 1.384, 2.609}, Green, {}, .046);
    // Boiler backhead and the cab viewed through its double sash.
    box(P{-6.228, 3.803, 0}, P{2.807, .241, 2.594}, Green, {}, .025);
    box(P{-7.581, 3.268, 0}, P{.131, 1.062, 2.554}, Blue);
    box(P{-4.882, 3.267, 0}, P{.109, 1.084, 2.539}, Blue);
    box(P{-6.229, 3.232, -1.186}, P{2.671, 1.071, .138}, CarWall);
    box(P{-7.471, 3.206, 0}, P{.117, 1.073, 2.36}, CarWall);
    for (float z : {-.977f, -.577f, .175f, .647f, .998f})
        box(P{-7.415, 3.181, z}, P{.057f, 1.067f, .047f}, Rack);
    P lamp = {-6.367f, 3.512f, -.113f};
    drum(lamp + Y * .114f, Y, .029, .201, Rack);
    turn(lamp, Y, {{-.071, 0}, {-.061, .106}, {.014, .149}, {.089, .064}, {.091, 0}}, Lantern, 28);
    drum(lamp + Y * .052f, Y, .141, .022, Rack, 24);
    // Sight glasses with valve wheels, pressure dials and throttle quadrant.
    for (float x : {-5.343f, -5.612f, -6.991f}) {
        float z = x < -6.5 ? .329f : .754f;
        P v = P{x, 3.014, z};
        drum(v, Y, .028, .573, Rack, 16);
        for (float offset : {-.136f, .162f}) {
            drum(v + Y * offset, Y, .049, .093, Iron, 14);
            drum(v + Y * offset + Z * .052f, Z, .015, .118, Rack, 14);
            hoop(v + Y * offset + Z * .113f, Z, .069, .011, Rack, 24);
        }
        P dial = v + Y * .301f;
        drum(dial, Z, .103, .137, Iron, 24, .014);
        drum(dial + Z * .069f, Z, .081, .009, Linen, 32);
        bar(dial + Z * .076f, dial + Z * .076f + Y * .047f - X * .036f, .009, .008, Rack);
    }
    for (int j = 0; j < 4; j++) {
        P foot = P{-5.866f - j * .074f, 2.776, .923};
        P top = foot - X * (.163f + j * .03f) + Y * (.192f - .044f * j);
        bar(foot, top, .024, .029, Iron);
        drum(top, Z, .028, .126, Rack, 16, .009);
    }
    pipe3(P{-7.2f, 3.469f, .872f}, P{-5.126f, 3.469f, .872f}, .018, Rack, 14);
    pipe3(P{-5.126f, 3.469f, .872f}, P{-5.126f, 2.729f, .872f}, .019, Rack, 14);
    for (float s : {-1.f, 1.f}) {
        P v = Z * s;
        for (float x : {-7.583f, -6.955f, -5.98f, -4.883f})
            box(P{x, 3.328, s * 1.275f}, P{.213, .991, .166}, Green, {}, .017);
        for (float x : {-6.481f, -5.429f}) {
            for (float side : {-1.f, 1.f}) {
                box(P{x + side * .407f, 3.242, s * 1.315f}, P{.047, .919, .054}, Brass, {}, .009);
                box(P{x, 3.242f + side * .437f, s * 1.315f}, P{.804, .049, .054}, Brass, {}, .006);
            }
            tint = x > -5.9f ? .963f : .634f;
            if (s > 0) {
                b = &glazing;
                quad(P{x - .403f, 2.816f, 1.331f}, P{x + .403f, 2.816f, 1.331f},
                     P{x + .403f, 3.665f, 1.331f}, P{x - .403f, 3.665f, 1.331f}, Z, CutGlass);
                b = &engine;
            } else
                box(P{x, 3.242, -1.332}, P{.777, .843, .023}, Dim);
            tint = 1;
            box(P{x, 3.526, s * 1.37f}, P{.784, .023, .045}, Brass);
            box(P{x, 2.826, s * 1.359f}, P{.881, .059, .095}, Wood, {}, .012);
            for (float h : {-.356f, .356f})
                for (float y : {2.871f, 3.424f, 3.619f}) stud(P{x + h, y, s * 1.358f}, v, .015, Gold);
            box(P{x, 3.479, s * 1.366f}, P{.823, .046, .039}, Wood);
        }
        box(P{-7.276f, 3.24, s * 1.257f}, P{.659, .94, .117}, Green, {}, .012);
        box(P{-6.218f, 2.783, s * 1.267f}, P{2.803, .123, .112}, Green);
        box(P{-6.218f, 3.683, s * 1.267f}, P{2.803, .062, .112}, Green);
        for (float y : {1.901f, 2.068f, 2.646f, 3.799f})
            box(P{-6.22, y, s * 1.318f}, P{2.94, .029, .043}, Brass);
        for (float x : {-7.62f, -6.922f})
            pipe3(P{x, 1.422, s * 1.423f}, P{x, 3.761, s * 1.423f}, .032, Silver);
        for (int j = 0; j < 19; j++) stud(P{-7.622f + .155f * j, 2.529f, 1.309f * s}, v, .023, Green);
        box(P{-4.783, 3.325, s * .981f}, P{.16, 1.254, .781}, Blue, {}, .03);
        drum(P{-4.689, 3.441, s * 1.028f}, X, .231, .077, Lit, 32);
        ring(P{-4.631, 3.441, s * 1.028f}, X, .251, .204, .063, Brass, 56);
        box(P{-4.631f, 3.484f, s * 1.028f}, P{.046, .021, .441}, Iron);
        bolts(P{-4.596f, 3.441f, s * 1.028f}, X, .228f, 11, .012f, Iron);
    }
    for (int j = -12; j <= 12; j++) {
        float z = .124f * j;
        box(P{-6.261, 4.076f - .091f * z * z, z}, P{3.412, .145, .133}, Iron, rotateX(.182f * z));
        box(P{-6.261, 4.16f - .091f * z * z, z}, P{3.352, .047, .132}, Snow, rotateX(.182f * z));
    }
    // The walk catches powder at the edge. Hot metal stays bare around the firebox.
    for (float s : {-1.f, 1.f}) {
        for (int i = 0; i < 18; i++) {
            int g = i * 1321 + int(s) * 13827;
            float x = 3.281f - i * .614f + .116f * rand01(g);
            if (rand01(g + 11) < .209) continue;
            deposit(P{x, 1.826, s * 1.212f}, X, .391f + .61f * rand01(g + 1), .093f,
                    .026f + .039f * rand01(g + 2), g);
            if (i < 13 && rand01(g + 24) > .49f)
                deposit(P{x, 2.901, s * 1.125f}, X, .149f + .667f * rand01(g + 2), .027f, .023f,
                        g + 27);
        }
        for (int i = 0; i < 7; i++) {
            float x = -4.927f - i * .441f;
            deposit(P{x, 3.961, s * 1.489f}, X, .673f, .103f, .073f, i * 267);
        }
        deposit(P{3.797f, 1.826, s * .607f}, Z, .711f, .099f, .074f, 333 + (int)s);
        if (s > 0) deposit(P{3.825f, 1.587, s * .739f}, Z, .697f, .079f, .048f, 87);

        deposit(P{3.687f, 2.16f, s * 1.034f}, X, .208f, .091f, .038f, (int)s * 219);
    }
    deposit(P{3.574, 3.911, 0}, X, .363f, .132f, .038f, 12062);
    // Steam delivery elbows and the little lubricators on the running plate
    for (float s : {-1.f, 1.f}) {
        P out = Z * s;
        for (float x : {-.744f, -3.677f, 2.174f}) {
            P p = P{x, 1.942f, s * 1.039f};
            drum(p, Y, .097, .226, Iron, 20, .011);
            drum(p + .119f * Y, Y, .109, .044, Brass, 24, .008);
            nut(p + Y * .153f, Y, .034, Gold);
        }
        P last = {2.553, 2.638, s * .929f};
        for (int i = 1; i <= 17; i++) {
            float a = PI * .5f * i / 17.f;
            P cur = P{2.553f, 2.344f + .294f * cosf(a), s * (.929f + .209f * sinf(a))};
            pipe3(last, cur, .112f, Iron, 20);
            last = cur;
        }
        drum(P{2.553, 2.099, s * 1.138f}, Y, .113, .504, Iron, 32);
        for (float y : {1.896f, 2.212f, 2.317f})
            ring(P{2.553, y, s * 1.138f}, Y, .138f, .109f, .036f, Steel, 32);
        for (float x : {-4.489f, -3.47f, -2.398f, -1.348f, -.231f, .827f}) {
            for (int j = 0; j < 16; j++) {
                float phi = .422f + j * .108f;
                P n = Y * cosf(phi) + out * sinf(phi);
                stud(P{x, 2.656, 0} + n * .982f, n, .015, Green);
            }
        }
    }
    engine.submit();
}
void cars() {
    b = &carriages;
    bone = 1;
    bogie(-9.466);
    bogie(-13.04);
    box(P{-11.23, 1.261, 0}, P{6.669, .52, 2.489}, Black);
    box(P{-11.23, 2.183, 0}, P{6.469, 1.771, 2.723}, Green, {}, .094);
    for (float s : {-1.f, 1.f}) {
        for (float y : {1.583f, 2.889f, 3.094f})
            box(P{-11.23, y, s * 1.372f}, P{6.46, .043, .04}, y > 3 ? Steel : Brass);
        for (int j = 0; j < 8; j++) {
            float x = -14.311f + j * .875f;
            box(P{x, 2.224, s * 1.382f}, P{.064, 1.715, .051}, Blue);
            for (int i = 0; i < 9; i++)
                stud(P{x, 1.611f + i * .176f, s * 1.405f}, Z * s, .023, Steel, 6);
        }
        ladder(P{-14.147, .544, s * 1.419f}, 8);
    }
    for (int i = 0; i < 516; i++) {
        float x = 5.81f * R() - 2.92f, z = 2.309f * R() - 1.151f;
        box(P{x - 11.23f, 3.083f + .51f * (1 - x * x * .108f - z * z * .52f), z}, P{.234, .219, .252},
            R() > .91 ? Snow : Coal, rotateZ(R() * 2));
    }
    for (int j = 0; j < 3; j++) {
        float x = -23.72f - 17.64f * j;
        bogie(x + 5.459f);
        bogie(x - 5.459f);
        box(P{x, 1.06, 0}, P{16.89, .345, 2.649}, Iron);
        box(P{x, .777, 0}, P{7.257, .538, 1.981}, Black);
        // Hollow saloon. Light actually travels between the two window walls.
        box(P{x, 1.746, 0}, P{16.8, 1.109, 2.788}, Maroon, {}, .043);
        box(P{x, 3.486, 0}, P{16.8, .296, 2.788}, Maroon, {}, .024);
        box(P{x, 3.362, 0}, P{16.62, .064, 2.624}, CarWall);
        for (float side : {-1.f, 1.f}) {
            // End vestibule, steps and accordion bellows between cars
            box(P{x + side * 7.873f, 2.609, 0}, P{1.036, 2.067, 2.772}, Maroon, {}, .043);
            box(P{x + side * 8.587f, 2.359, 0}, P{.457, 2.442, 1.791}, Black, {}, .062);
            for (int r = 0; r < 6; r++)
                box(P{x + side * (8.436f + r * .068f), 2.372, 0}, P{.036, 2.509, 1.904}, Iron, {},
                    .009);
        }
        // Face-to-face upholstered booths, brass luggage racks and shaded table lamps.
        for (int k = -5; k <= 5; k++) {
            float xx = x + k * 1.318f;
            int index = 34 + 101 * j + k;
            float val = rand01(index * 31);
            float power = val < .159f   ? .042f
                          : val < .318f ? .196f
                                        : .626f + rand01(index * 107) * .795f;
            if (j == 0 && (k == -2 || k == 4)) power = .051f;
            if (j == 0 && k == 1) power = .281f;
            tint = power;
            float lampZ = .563f + rand01(index * 347) * .391f;
            float lampHeight = 2.687f + .126f * rand01(index * 11);
            P lt = {xx, lampHeight, lampZ};
            if (rand01(index * 23) > .317f) {
                drum(lt + Y * .429f, Y, .014, .871, Rack, 8);
                drum(lt + Y * .148f, Y, .041, .117, Rack, 12, .008);
                turn(lt, Y, {{-.064, .147}, {-.051, .156}, {.091, .072}, {.099, .06}, {.1, 0}},
                     Lantern, 24);
                hoop(lt - Y * .059f, Y, .152, .007, Rack, 24, 5);
                turn(lt, Y, {{-.099, 0}, {-.091, .047}, {-.039, .061}}, Lantern, 18);
            }
            if (k % 2 == 0) {
                P glow = {xx - .114f, 3.226f, -.181f};
                drum(glow + Y * .062f, Y, .171, .067, Rack, 16);
                turn(glow, Y, {{-.061, 0}, {-.026, .106}, {.016, .147}, {.046, .153}}, Lantern, 24);
            }
            // Walls are well behind the occupants' side of the saloon.
            box(P{xx, 2.773, -.661}, P{1.319, 1.198, .047}, CarWall);
            box(P{xx, 2.752, -.62}, P{1.111, .878, .062}, Mohair, {}, .02);
            box(P{xx, 2.718, -.576}, P{1.032, .784, .036}, Linen, {}, .015);
            for (float off : {-.473f, .475f})
                box(P{xx + off, 2.724, -.541}, P{.029, .831, .033}, Rack);
            for (float off : {2.464f, 3.041f}) box(P{xx, off, -.549}, P{1.005, .037, .036}, Rack);
            for (float d : {-1.f, 1.f}) {
                P seat = {xx + d * .542f, 2.278f, .66f};
                box(seat, P{.13, .714, 1.208}, Mohair, rotateZ(-d * .12f), .054);
                box(seat + Y * .291f, P{.156, .164, 1.129}, Mohair, {}, .059);
                if (rand01(index + int(d) * 737) > .27)
                    box(seat + P{d * .016f, .324, .077}, P{.173, .131, .521}, Linen, {}, .029);
                // Curved grab handles
                hoop(seat + P{0, .362, -.472}, X, .079, .01, Rack, 14, 6);
            }
            if ((k == 0 && j == 0) || (k == -4 && j != 2) || k == 3) {
                // Travelling blanket folded over one end of a seat.
                float rand = rand01(index + 56);
                for (int row = 0; row <= 16; row++)
                    for (int col = 0; col <= 16; col++) {
                        float a = row / 16.f, t = col / 16.f;
                        float hem = .017f * sinf(t * 10.72f + rand) + .008f * sinf(t * 38.f);
                        float theta = PI * clamp((a - .231f) / .438f, 0.f, 1.f);
                        float xoffset = (.106f + hem) * cosf(theta);
                        float height = 2.581f + .139f * sinf(theta) - max(0.f, .231f - a) * 1.145f -
                                       max(0.f, a - .669f) * 1.13f;
                        tint = .76f + .14f * sinf(t * 18.7f) + .291f * (col == 13 || col == 2);
                        int v = point(
                            P{xx + .558f + xoffset, height + hem, .811f + .394f * t},
                            simd_normalize(P{cosf(theta), sinf(theta), .43f * cosf(t * 26)}), Cord);
                        if (row && col) face(v - 18, v - 1, v, v - 17);
                    }
                tint = power;
            }
            if (k % 2 == 1 || k % 2 == -1) {
                box(P{xx + .659f, 2.846, .313}, P{.057, 1.125, 1.974}, CarWall);
                box(P{xx + .659f, 3.123, .814}, P{.111, .087, 1.141}, Rack);
            }
            box(P{xx, 3.031, 1.127}, P{1.324, .027, .402}, Rack);
            for (float z : {.916f, 1.266f})
                pipe3(P{xx - .662f, 3.113, z}, P{xx + .662f, 3.113, z}, .011, Rack);
            if ((j == 0 && (k == 0 || k == 3 || k == -3)) || rand01(index * 18) > .763) {
                P bag = {xx + .117f * rand01(index) - .041f, 3.159f, 1.144f};
                box(bag + Y * .117f, P{.232, .039, .108}, Rack, {}, .012);
                for (float r : {-1.f, 1.f}) {
                    box(bag + P{r * .152f, .014, .149}, P{.049, .088, .028}, Rack, {}, .011);
                    box(bag + P{r * .152f, .024, .162}, P{.022, .04, .013}, Linen);
                }
                box(bag, P{.58, .204, .292}, Mohair, {}, .031);
                for (float off : {-.193f, .193f})
                    box(bag + X * off, P{.043, .215, .295}, Rack, {}, .014);
            }
            tint = 1;
        }
        for (int k = -9; k <= 9; k++) {
            float z = k * .163f;
            box(P{x, 3.882f - .139f * z * z, z}, P{17.083, .183, .178}, Blue, rotateX(.276f * z));
            box(P{x, 3.992f - .139f * z * z, z}, P{16.99, .089, .176}, Snow, rotateX(.276f * z));
        }
        for (int k = 0; k < 9; k++) {
            float xx = x - 6.878f + 1.712f * k;
            drum(P{xx, 4.022, 0}, Y, .151, .239, Iron, 12);
            drum(P{xx, 4.135, 0}, Y, .204, .061, Snow, 12);
        }
        for (float s : {-1.f, 1.f}) {
            for (float y : {1.32f, 1.491f, 2.178f, 3.421f, 3.552f})
                box(P{x, y, s * 1.411f}, P{16.79, .045, .043}, y == 1.32f ? Black : Gold);
            box(P{x, 2.218, s * 1.456f}, P{16.79, .061, .081}, Wood);
            for (int k = -5; k <= 5; k++) {
                float xx = x + k * 1.318f;
                // The glass is drawn only once from outside each carriage.
                for (float edge : {-.604f, .604f}) {
                    box(P{xx + edge, 2.817, s * 1.351f}, P{.113, 1.12, .171}, Maroon, {}, .008);
                    box(P{xx + edge * .887f, 2.817, s * 1.414f}, P{.074, 1.123, .087}, Wood, {},
                        .014);
                    for (float y : {2.416f, 3.224f})
                        stud(P{xx + edge * .879f, y, s * 1.461f}, Z * s, .011, Brass);
                }
                for (float y : {2.297f, 3.341f})
                    box(P{xx, y, s * 1.413f}, P{1.108, .066, .085}, Wood, {}, .014);
                if (s > 0) {
                    b = &glazing;
                    tint = .423f + .57f * rand01(j * 371 + k * 523);
                    quad(P{xx - .521f, 2.314f, 1.403}, P{xx + .521f, 2.314f, 1.403},
                         P{xx + .521f, 3.331f, 1.403}, P{xx - .521f, 3.331f, 1.403}, Z, CutGlass);
                    tint = 1;
                    b = &carriages;
                } else
                    box(P{xx, 2.817, s * 1.4f}, P{1.03, 1.009, .014}, Dim);
                box(P{xx, 3.086, s * 1.428f}, P{1.127, .042, .067}, Wood, {}, .008);
                box(P{xx, 3.197, s * 1.429f}, P{.032, .211, .06}, Wood);
                box(P{xx, 2.358, s * 1.459f}, P{.117, .028, .034}, Brass, {}, .006);
                box(P{xx, 1.842, s * 1.408f}, P{1.178, .522, .052}, Velvet, {}, .023);
                box(P{xx, 1.84, s * 1.446f}, P{1.086, .433, .05}, Maroon, {}, .02);
                for (float side : {-1.f, 1.f}) {
                    int id = 275 * k + 71 * j + 151 * int(side);
                    float w = .04f + .289f * powf(rand01(id + 21), 1.412f);
                    if (rand01(id + 71) < .123f) w = .577f;
                    if (j == 0 && (k == -1 || k == 4)) w = side < 0 ? .641f : .294f;
                    if (j == 0 && (k == 0 || k == 3)) w = side < 0 ? .088f : .051f;
                    if (s < 0) continue;
                    tint = (.52f + .924f * rand01(id + 314)) *
                           (j == 0 && (k == -2 || k == 4) ? .12f : 1.f);
                    // Bunched linen. The folds have depth and gather below the rail.
                    for (int iy = 0; iy <= 8; iy++)
                        for (int ix = 0; ix <= 26; ix++) {
                            float u = ix / 26.f, t = iy / 8.f;
                            float pleat = u * PI * 8 + 1.06f * t + rand01(id) * 5.113f;
                            float span = w * (.907f + .215f * cosf(t * 6.21f + .431f)) + .029f * t;
                            P pos = P{xx + side * (.54f - u * span), 2.274f + 1.077f * t,
                                      1.304f + .038f * cosf(pleat) + .021f * sinf(t * 4.91f)};
                            int v = point(pos, simd_normalize(Z - X * side * sinf(pleat) * .921f),
                                          Curtain);
                            if (ix && iy) face(v, v - 1, v - 28, v - 27);
                        }
                    tint = 1;
                }
                if (s > 0) {
                    int id = 1783 * j + 22 * k;
                    float drop = .061f + .833f * powf(rand01(id + 117), 4.1f);
                    if (j == 0 && k == 0) drop = .059f;
                    tint = .421f + .87f * rand01(id * 4);
                    box(P{xx, 3.346f - drop * .5f, 1.362}, P{1.032f, drop, .018f}, Shade);
                    pipe3(P{xx - .499f, 3.344f - drop, 1.372}, P{xx + .499f, 3.344f - drop, 1.372},
                          .013, Rack);
                    tint = 1;
                }
            }
            for (float d : {-1.f, 1.f}) {
                float e = x + d * 7.83f;
                box(P{e, 2.347, s * 1.411f}, P{.934, 2.26, .066}, Wood);
                box(P{e, 2.837, s * 1.461f}, P{.691, .937, .032}, Dim);
                box(P{e, 1.751, s * 1.451f}, P{.733, .819, .052}, Maroon);
                for (float shift : {-.489f, .489f})
                    pipe3(P{e + shift, 1.201, s * 1.519f}, P{e + shift, 2.754, s * 1.519f}, .029,
                          Gold);
                ladder(P{e, .612, s * 1.338f}, 3);
            }
        }
        if (j == 2)
            for (float s : {-1.f, 1.f}) lantern(P{x - 8.492f, 1.86, s * 1.183f}, .145, -X, Redlamp);
    }
    for (int j = 0; j < 3; j++)
        for (float s : {-1.f, 1.f}) {
            float x = -23.72f - 17.64f * j;
            for (int i = 0; i < 38; i++) {
                int g = j * 1842 + i * 271 + int(s) * 183;
                float xx = x - 8.19f + .44f * i;
                deposit(P{xx, 3.719f, s * 1.489f}, X, .514f + .345f * rand01(g + 1), .123f,
                        .05f + .079f * rand01(g), g);
                if (rand01(g + 4) > .361f)
                    deposit(P{xx, 2.246f, s * 1.479f}, X, .489f, .054f, .041f, g + 194);
            }
        }
    glazing.submit();
    carriages.submit();
}
