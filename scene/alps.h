// The line is level. The valley descends under it by a little over 100 m.
float land(float x, float z);
void line() {
    b = &track;
    bone = 0;
    for (float s : {-1.f, 1.f}) {
        for (int i = -16; i < 15; i++) {
            // Place the rail joints at the score's first double impact.
            float x = i * 17.4f + 2.589f;
            if (i < 11) {
                float seam = x + 8.7f;
                box(P{seam, -.087f, s * .795f}, P{.617, .081, .027}, Iron, {}, .006f);
                for (float d : {-.219f, -.083f, .083f, .219f})
                    nut(P{seam + d, -.087f, s * .811f}, Z * s, .023, Steel);
            }
            box(P{x, -.027, s * .765f}, P{17.393, .054, .081}, Track, {}, .007);
            box(P{x, -.086, s * .765f}, P{17.392, .083, .031}, Steel);
            box(P{x, -.144, s * .765f}, P{17.392, .03, .151}, Steel);
            box(P{x, -.101, s * .545f}, P{17.39, .119, .063}, Iron);
        }
    }
    for (int i = -445; i <= 422; i++) {
        float x = i * .635f;
        box(P{x, -.243, 0}, P{.258, .162, 2.613}, Wood);
        if (x < 132)
            for (float s : {-1.f, 1.f}) {
                box(P{x, -.162, s * .872f}, P{.227, .071, .20}, Iron);
                drum(P{x, -.121, s * .91f}, Y, .044, .068, Iron, 6);
                int seed = 831 * i + int(s);
                if (rand01(seed) > .26f)
                    deposit(P{x, -.135f, s * 1.078f}, X, .356f + .468f * rand01(seed + 1), .141f,
                            .076f, seed);
            }
    }
    box(P{0, -.491, 0}, P{565, .474, 5.845}, Snow);
    box(P{0, -.355, 0}, P{565, .254, 2.314}, Gravel);
    for (float s : {-1.f, 1.f})
        box(P{0, -.244, s * 1.594f}, P{565, .231, 1.135}, Snow, rotateX(.082f * s));
    for (float s : {-1.f, 1.f}) {
        int seed = int(s) * 142412;
        for (int j = 0; j <= 2064; j++) {
            float x = -211.f + .179f * j;
            float height = .071f + .022f * sinf(x * .806f) + .016f * sinf(3.481f * x) +
                           .038f * (rand01(seed + j) - .5f);
            for (int k = 0; k <= 9; k++) {
                float t = k / 9.f;
                float z = .964f + t * 1.531f;
                float h = height * (.841f + .375f * rand01(j * 185 + seed + k)) * sinf(PI * t);
                int v = point(P{x, -.162f + h + .058f * t, z * s},
                              simd_normalize(Y + Z * s * (t - .4f) * .68f), Snow);
                if (k && j) face(v, v - 1, v - 11, v - 10);
            }
        }
    }
    track.submit();
    b = &bridge;
    // Spandrels and arch barrels are closed by two rings of individually cut voussoirs.
    for (int k = -4; k < 6; k++) {
        float x = 14 + 28 * k;
        for (float s : {-1.f, 1.f}) {
            P p = {x, -16.17f, 0};
            auto arch = [&](float a, float r, float z) {
                return p + P{r * cosf(a), r * sinf(a), s * z};
            };
            for (int j = 0; j < 52; j++) {
                float a = j * PI / 52, c = (j + 1) * PI / 52;
                P q = arch(a, 11.72f, 2.711f), r = arch(c, 11.72f, 2.711f);
                quad(q, r, P{r.x, -.812f, r.z}, P{q.x, -.812f, q.z}, Z * s, Stone);
                quad(q, r, arch(c, 11.72f, 0), arch(a, 11.72f, 0), P{-cosf(a), -sinf(a), 0},
                     Darkstone);
                tint = .665f + .73f * R();
                for (int m = 0; m < 2; m++) {
                    float key = j == 26 || j == 25 ? .158f : 0;
                    float ri = m == 0 ? 11.632f : 12.94f, ro = m == 0 ? 12.83f : 13.277f + key;
                    float h = (m == 0 ? 2.824f : 2.903f) +
                              .062f * (rand01(7121 * k + 12 * j + 33 * m) - .5f);
                    ro += .073f * (rand01(1213 * k + 41 * j + 7 * m) - .5f);
                    ri += .066f * (rand01(6225 * k + 313 * j + 2 * m) - .5f);
                    float n = a + .0012f, u = c - .0012f;
                    P v = arch(n, ri, h), w = arch(u, ri, h), y = arch(u, ro, h), z = arch(n, ro, h);
                    quad(v, w, y, z, Z * s, Darkstone);
                    P endN = Y * cosf(c) - X * sinf(c);
                    quad(w, y, arch(u, ro, 2.688f), arch(u, ri, 2.688f), endN, Darkstone);
                    quad(v, z, arch(n, ro, 2.688f), arch(n, ri, 2.688f), -endN, Darkstone);
                    quad(v, w, arch(u, ri, 2.689f), arch(n, ri, 2.689f), P{-cosf(a), -sinf(a), 0},
                         Darkstone);
                    quad(y, z, arch(n, ro, 2.701f), arch(u, ro, 2.701f), P{cosf(a), sinf(a), 0},
                         m && fabsf(cosf(a)) < .71f ? Snow : Stone);
                }
                tint = 1;
                int seed = k * 3454 + j * 271 + int(s);
                float a0 = (a + c) * .5f;
                if (sinf(a0) > .513f && rand01(seed) > .13f) {
                    deposit(arch(a0, 13.288f, 2.831f), P{-sinf(a0), cosf(a0), 0},
                            .434f + .857f * rand01(seed + 6), .142f,
                            .046f + rand01(seed + 87) * .134f, seed);
                    if (rand01(seed + 2) < .553f) {
                        for (int i = 0; i < 5; i++) {
                            float length = .086f + rand01(i * 114 + seed) * .691f;
                            turn(arch(a0 + i * .005f, 13.302f, 2.923f), Y,
                                 {{-length, .001f}, {-.081f, .027f}, {.012f, .038f}}, Snow, 6);
                        }
                    }
                }
            }
        }
    }
    for (int j = -4; j <= 6; j++) {
        float x = j * 28;
        float y = land(x, 0);
        if (y < -18) {
            float w = (17 + y) * -.022f;
            for (int j = 0; j < 3; j++) {
                float dx = 5.32f + 2 * w + j * .82f;
                float dz = 5.86f + w * 1.89f + j * .87f;
                float y0 = y + .88f - 1.184f * j - (j == 2 ? 2.4f : 0.f);
                box(P{x, y0, 0}, P{dx, j == 2 ? 6.f : 1.197f, dz}, Darkstone, {}, .137);
                if (j != 2)
                    deposit(P{x, y0 + .577f, dz * .482f}, X, dx, .271f, .229f, 71 * j + int(x));
            }
        }
        box(P{x, -8.575, 0}, P{4.597, 15.601, 5.407}, Stone);
        box(P{x, -16.333, 0}, P{5.317, .963, 6.128}, Darkstone, {}, .164);
        box(P{x, -15.844, 0}, P{5.337, .102, 6.161}, Snow);
        box(P{x, -17.016, 0}, P{4.931, .448, 5.719}, Darkstone, {}, .065);
        for (float s : {-1.f, 1.f}) {
            quad(P{x - 2.311f, -17, s * 2.729f}, P{x + 2.311f, -17, s * 2.729f},
                 P{x + 4.617f, -121, s * 4.768f}, P{x - 4.617f, -121, s * 4.768f}, Z * s, Stone);
            quad(P{x + s * 2.311f, -17, -2.729}, P{x + s * 2.311f, -17, 2.729},
                 P{x + s * 4.617f, -121, 4.768}, P{x + s * 4.617f, -121, -4.768}, X * s, Darkstone);
            box(P{x, -8.856, s * 2.715f}, P{1.937, 14.074, .415}, Darkstone, {}, .099);
            box(P{x, -13.259, s * 2.877f}, P{2.267, .385, .524}, Stone, {}, .08);
            box(P{x, -13.031, s * 2.877f}, P{2.301, .105, .547}, Snow);
            box(P{x, -1.928, s * 2.848f}, P{2.34, .856, .463}, Stone, {}, .098);
        }
    }
    for (float s : {-1.f, 1.f}) {
        // Drain outlets, ice runs, course supports and staggered parapet copings.
        for (int j = 0; j < 140; j++) {
            float a = -111.f + j * 2.f;
            for (int m = -1; m <= 1; m += 2) {
                float x = a + m * .492f;
                float width = .969f + rand01(j * 37 + m) * .034f;
                box(P{x, -.453f, s * 3.161f}, P{width, .264, .142}, Stone, {}, .026f);
            }
            box(P{a, -1.633f, s * 2.925f}, P{.23, .372, .306}, Darkstone, {}, .031f);
            box(P{a, -1.493f, s * 3.032f}, P{.37, .141, .211}, Stone, {}, .027);
            if (j % 4 == 1) {
                turn(P{a, -.968f, s * 3.051f}, Z * s,
                     {{0, .139f}, {.227f, .127f}, {.227f, .101f}, {-.04f, .101f}}, Iron, 18);
                for (int k = 0; k < 7; k++) {
                    float l = .246f + rand01(j * 51 + k) * .904f;
                    turn(P{a - .083f + k * .029f, -1.057f, s * 3.25f}, Y,
                         {{-l, .001f}, {-.151f, .031f}, {0, .042f}}, Snow, 6);
                }
            }
        }
        box(P{28, -.924, s * 2.754f}, P{280, 1.176, .664}, Darkstone, {}, .061);
        box(P{28, -1.51, s * 2.804f}, P{280, .16, .535}, Stone, {}, .04);
        box(P{28, -.339, s * 2.889f}, P{280, .361, .602}, Stone, {}, .056);
        box(P{28, -.151, s * 2.889f}, P{280, .159, .644}, Snow, {}, .057);
        for (int j = -56; j <= 84; j++) {
            float x = 2 * j;
            box(P{x, .429, s * 2.887f}, P{.064, 1.075, .069}, Iron);
            box(P{x, .021, s * 2.887f}, P{.144, .266, .143}, Black);
            if (j < 84) {
                bar(P{x, .133, s * 2.893f}, P{x + 2, .712, s * 2.893f}, .04, .044, Iron);
                bar(P{x, .712, s * 2.893f}, P{x + 2, .133, s * 2.893f}, .04, .044, Iron);
            }
        }
        for (float y : {.16f, .744f, .961f}) box(P{28, y, s * 2.889f}, P{280, .048, .064}, Iron);
        box(P{28, 1, s * 2.889f}, P{280, .041, .07}, Snow);
        for (int i = 0; i < 669; i++) {
            float x = R() * 278 - 111, h = .181f + .978f * powf(R(), 3);
            box(P{x, -.19f, s * 3.18f}, P{R() * .638f + .132f, .122, .09}, Snow);
            turn(P{x, -.24f, s * 3.187f}, Y, {{-h, .002}, {0, .013f + R() * .042f}}, Snow, 4);
        }
    }
    for (int i = -4; i <= 6; i++)
        for (float s : {-1.f, 1.f}) {
            float x = i * 28;
            deposit(P{x, -15.816f, s * 3.036f}, X, 5.261f, .163f, .143f, 931 + i);
            deposit(P{x, -13.023f, s * 3.092f}, X, 2.34f, .186f, .15f, i * 16 + 7);
            for (int k = 0; k < 3; k++) {
                float y = -20.9f - 9.71f * k, w = (17 + y) * -.022f;
                box(P{x, y, 0}, P{4.946f + 2 * w, .278f, 5.63f + w * 2}, Darkstone, {}, .045);
                deposit(P{x, y + .139f, s * (2.791f + w)}, X, 4.791f + 2 * w, .147f, .111f,
                        7 + i * 91 + k);
            }
        }
    bridge.submit();
}
float lerp(float a, float b, float t) {
    return a + (b - a) * t;
}
float smooth(float x) {
    x = std::clamp(x, 0.f, 1.f);
    return x * x * (3 - 2 * x);
}
float noise(float x, float y) {
    int i = floorf(x), j = floorf(y), k = 1721 * i + j;
    float a = smooth(x - i), b = smooth(y - j);
    return lerp(lerp(rand01(k), rand01(k + 1721), a), lerp(rand01(k + 1), rand01(k + 1722), a), b);
}
float land(float x, float z) {
    float d = fabsf(z), ax = x > 20 ? (x - 20) * .698f : (20 - x) * .787f;
    float q = .57f * noise(x * .021f, z * .021f) + .29f * noise(x * .051f, z * .051f) +
              .11f * noise(x * .113f, z * .113f) + .048f * noise(x * .247f, z * .247f);
    float a = ax - 104.f + (q - .5f) * 24.f + 4.f * sinf(x * .109f + z * .053f);
    float f = smooth((d - 3.f) / 95);
    float bez = std::min(a, -.41f);
    float ramp = (q - .44f) * 42.f;
    float h = std::min(76.f, a * .55f) + ramp;
    if (z < 0) {
        h +=
            (d * .064f - 30) + 24.f * sin(.017f * x + .021f * z) + 10.f * cosf(.017f * z - .061f * x);
        h = std::min(h, 19.f + .024f * d + 11.f * sinf(x * .021 + z * .033) + 5.f * cosf(x * .037) +
                            .417f * ramp);
        h = std::max(h, -101.f);
    } else
        h += .11f * d - 37.f - 14.f * cosf(.038 * x + .052 * z);
    float cuts = (noise(x * .112f + 1.31f, z * .067f) - .534f) * 7.61f +
                 (noise(x * .213f, z * .146f) - .5f) * 3.113f;
    float cliff = smooth((d - 3.2f) / 9.f);
    return lerp(bez, h, f) + smooth((d - 4) / 26) * ramp * .14f + cliff * cuts;
}
void hill(int nx, int nz, float span, float lo, float hi) {
    float dx = span / nx, dz = (hi - lo) / nz;
    for (int j = 0; j <= nz; j++)
        for (int i = 0; i <= nx; i++) {
            float x = -.5f * span + i * dx, z = lo + j * dz;
            float h = land(x, z);
            P n = simd_normalize(P{(land(x - dx, z) - land(x + dx, z)) / (2 * dx), 1,
                                   (land(x, z - dz) - land(x, z + dz)) / (2 * dz)});
            int k = point(P{x, h, z}, n, Snow);
            if (i && j) face(k, k - 1, k - nx - 2, k - nx - 1);
        }
}
float ridge(float x, float z, float r) {
    // Warped ridges, broken by glacial gullies
    float s = .0113f * r + 14.f, f = 0, g = .53f;
    float a = x / r * 5.5f + 31.6f + s, d = z / r * 5.5f + 19.71f;
    float w = noise(a * .96f, d * .71f);
    a += w * .847f;
    for (int k = 0; k < 8; k++) {
        float h = 1 - abs(2 * noise(a + (.021f * k) * noise(a * .69f, d * .53f), d) - 1.f);
        f += h * h * g;
        float t = a;
        a = (a * 1.75f - d * 1.05f) + 13.46f;
        d = 1.05f * t + d * 1.75f - 18.f;
        g *= .512f;
    }
    return f;
}
void range(float r, float high, float base, int nx, int nz) {
    int k0 = b->vert.size();
    float arc = 4.53f;
    for (int i = 0; i <= nx; i++) {
        float t = -2.35f + arc * i / nx;
        P u = X * sinf(t) - Z * cosf(t);
        float envelope =
            .54f + .62f * noise(t * 6.f + r, 11.42f + r) + .36f * noise(t * 12.43f, 13.833f + r);
        for (int j = 0; j <= nz; j++) {
            float a = float(j) / nz;
            P p = u * r * (.631f + .671f * a);
            float f = ridge(p.x, p.z, r);
            float summit = r > 2200 ? (.64f + .68f * expf(-fabsf((t - .084f) * 10.f)) +
                                       .42f * expf(-fabsf((t - .573f) * 8.41f)))
                                    : 1.f;
            float fall = powf(sinf(PI * clamp(a, .00001f, .99999f)), 1.92f);
            float h = base + (summit * envelope * (.556f + .759f * f) * high - base) * fall;
            p.y = h - (1.f - sinf(PI * a)) * 231;
            tint = f;
            int k = point(p, Y, Rock);
            if (i && j) face(k, k - 1, k - nz - 2, k - nz - 1);
        }
    }
    tint = 1;
    for (int i = 1; i < nx; i++)
        for (int j = 1; j < nz; j++) {
            int k = k0 + i * (nz + 1) + j;
            auto get = [&](int id) -> P {
                auto a = b->vert[id].p;
                return P{a.x, a.y, a.z};
            };
            P n = simd_normalize(
                simd_cross(get(k + nz + 1) - get(k - nz - 1), get(k + 1) - get(k - 1)));
            b->vert[k].n = {n.x, n.y, n.z};
        }
}
// Filtered forest occlusion, in the same world coordinates as the hillside.
const int resolution = 1536;
unsigned char forestOcclusion[resolution*resolution];
void footprint(P p, float scale) {
    float cx = (p.x + 512) * 1.5f, cz = (p.z + 512) * 1.5f, w = scale * .41f;
    for (int j = int(cz - w); j <= cz + w; j++)
        for (int i = int(cx - w); i <= cx + w; i++) {
            if (i < 0 || j < 0 || j >= resolution || i >= resolution) continue;
            float a = (i - cx) / w, d = (j - cz) / w;
            float q = max(.0f, 1 - a * a - d * d);
            unsigned char &v = forestOcclusion[j * resolution + i];
            v = static_cast<unsigned char>(v * (1.f - .758f * q * q));
        }
}
// Additional projecting boughs and twig fans on the foreground trees.
void dendrites(P p, float h, float width) {
    auto rand = [&](int s) { return rand01(int(p.x * 749 + p.z * 1391) + (s * 11433)); };
    float a = rand(7) * 6.283f;
    float lowest = .68f + .248f * rand(29);
    for (int j = 0; j < 83; j+=3) {
        float k = 1 - j / 84.f;
        a += 2.39 + .8 * rand(14 * j);
        P u = cosf(a) * X + sinf(a) * Z;
        P lateral = simd_cross(u, Y);
        float l = width * (.73f + .69f * rand(17 * j + 6)) * (.046f + 1.129f * powf(k, .844f));
        P base = p + Y * (h * (1.f - lowest * k));
        P tip = base + l * u - Y * l * (.283f + rand(419 * j + 9) * .682f);
        if (j % 4 == 2 && rand(83 * j) < .28f) continue;

        for (int side : {-1, 1}) {
            int prev = -1;
            float w = l * (.216f + .185f * rand(35 * j + 8));
            for (int i = 0; i <= 4; i++) {
                float t = i * .25f;
                P centre = base + (tip - base) * t - Y * (l * .112f * sinf(PI * t));
                P end =
                    centre +
                    (1 - .814f * t) * w * (.638f + .826f * rand(817 * j + i * 23 + side)) *
                        (float(side) * lateral + u * .658f - Y * (.421f + .49f * rand(27 * i + j)));
                if (i && i < 4 && j % 2 == 0) {
                    auto snow = -(.48f + .432f * rand(45 * j + i + side));
                    P dir = simd_normalize(u * .71f + float(side) * lateral - Y * .38f);
                    P nd = simd_normalize(Y * .68f + u * .42f + float(side) * lateral * .371f);
                    P extra = end + dir * w * .59f - Y * w * .31f;
                    tint = snow;
                    int l0 = point(centre, nd, Fir);
                    tint = snow * .71f;
                    point(end - u * .093f, nd, Fir);
                    tint = .311f;
                    point(extra, nd, Fir);
                    point(end + u * .112f, nd, Fir);
                    face(l0, l0 + 1, l0 + 2, l0 + 3);
                }
                tint = -.443f;
                int center = point(centre, simd_normalize(u * .487f + Y), Fir);
                tint = .462f;
                point(end, simd_normalize(u * .64f + Y * .387f + lateral * (float)side), Fir);
                if (i) face(prev, center, center + 1, prev + 1);
                prev = center;
            }
        }
    }
    tint = 1;
}
void fir(P p, float height, bool detailed) {
    if(b->vert.size()>555000 || b->tri.size()>2170000)b->submit();
    // Irregular whorls of snow-loaded boughs
    float w = height * (.075f + .122f * R()), a = 2 * PI * R(), dark = .53f + .74f * R();
    footprint(p, height);
    bool close = (p.x < -55 && p.x > -164 && p.z > -42 && p.z < 41) ||
                 (p.x > 93 && p.x < 164 && p.z > -31 && p.z < 29);
    if (close) {
        dendrites(p, height, w);
        w *= .651f;
    }
    if (detailed) turn(p, Y, {{-.83, .023f * height}, {.85f * height, .006f * height}}, Bark, 6);
    int tiers = detailed ? 8 : 5;
    for (int j = 0; j < tiers; j++) {
        float l = (j + .17f + rand01(j * 731 + int(p.x * 351)) * .261f) / tiers;
        float gap = .077f + .176f * rand01(int(p.x * 1842));
        float up = gap + (.951f - gap) * l, rr = w * (1 - .89f * l) * (.673f + .648f * R());
        float dy = height * (.139f + .078f * (1 - l)) * (detailed ? .636f : 1.f);
        int branches = detailed ? 9 : 6;
        P center =
              p + Y * height * up + X * height * l * l * (.067f * (rand01((int)(p.x * 124)) - .5f)),
          top = center + Y * std::min((1 - up) * height, dy);
        int k = b->vert.size();
        a += .75f;
        for (int m = 0; m < branches; m++) {
            float ang = (m + .473f * R()) * 2 * PI / branches + a;
            P u = cosf(ang) * X + sinf(ang) * Z;
            float r = rr * (m % 2 == 0 ? .312f + R() * .552f : .819f + .438f * R());
            P end = center + u * r + Y * height * ((R() - .43f) * .048f - .02f);
            float base =
                (.391f + .609f * l) * dark * (.811f + .3f * rand01(j * 179 + (int)(p.x * 74)));
            tint = base;
            point(end, simd_normalize(u + Y * (.21f + R() * .53f)), Fir);
        }
        tint = -dark*.69f;
        int peak=point(top,Y,Fir);
        for(int m=0;m<branches;m++){
            b->tri.push_back(k+m);
            b->tri.push_back(k+(m+1)%branches);
            b->tri.push_back(peak);
        }
    }
    tint = 1;
}
void valley() {
    memset(forestOcclusion,255,sizeof(forestOcclusion));
    b = &nearhill;
    bone = 0;
    hill(352, 241, 895, -513, 230);
    nearhill.submit();
    b = &mountains;
    range(723, 52, -27, 624, 56);
    range(1364, 163, -60, 1064, 86);
    range(2629, 416, -128, 2144, 137);

    mountains.submit();
    b = &woods;
    for (int i = 0; i < 47537; i++) {
        float x = 839 * (R() - .5f), z = 662 * R() - 513;
        if ((fabsf(z) < 5.583f || (z > 0 && z < 12.35f && x < -86)) ||
            (z > 2 && x > -123 && x < 177 && z > 52))
            continue;
        float q = noise(x * .031f, z * .031f);
        if (q < .23f || q > .87f) continue;
        float h = land(x, z);
        if (h > 136 || h < -117 || z < -395 || z > 103) continue;
        bool close = (z > -33 && x < -95 && x > -246 && fabsf(z) < 33) ||
                     (z > 0 && x > -142 && x < 184 && z < 41);
        float tall = (4.8f + R() * 10.2f) * (1.29f - .643f * q);
        fir(P{x, h - 1.56f, z}, tall, close);
    }
    // A belt of shorter trees at the two abutments
    for (int i = 0; i < 3126; i++) {
        float x = R() < .53f ? -176.f + 124.f * R() : 104.f + 126.f * R(), z = -83.f + 156.f * R();
        if (fabsf(z) < 6.713f || (x < 0 && z > 0 && z < 12.3f)) continue;
        float h = land(x, z);
        fir(P{x, h - 1.f, z}, 4 + R() * 6.331f, false);
    }

    woods.submit();
}
