// Motion score. Shot boundaries are on integer frames. Shutter samples stay inside the edit.
struct Uniform {
    Q image, eye, rx, uy, fw, train, lighting, sr, su, sf, focus;
    Q poses[40], nextCam, nextRx, nextUy, nextFw, nextPoses[40];
};
constexpr float speed = 9.633f;
float positionAt(float time) {
    return (time - 17.f) * speed;
}
Uniform block(int width, int height, int frame, int sample, int ns) {
    Uniform u = {};
    float r = (sample + .5f) / ns - .5f;
    float jitter = ns == 1 ? 0.f : fmodf(sample * .618034f + .473f, 1.f) - .5f;
    float shutter = frame < 114                   ? .077f + .126f * smooth((frame - 12.f) / 54.f)
                    : frame >= 348 && frame < 438 ? .275f
                                                  : .394f;
    float t = (frame + .5f + r * shutter) / 24.f;
    float x = positionAt(t);
    u.image = Q{(float)width, (float)height, t, 1.f / ns};
    P pos, look;
    float vf, focus = 0, defocus = .006, exposure = 1;
    if (frame < 114) {
        float a = t / 4.75f;
        pos = P{-2.478f + 3.92f * a - .238f * sinf(a * PI), .714f - .467f * sinf(a * PI),
                3.087f + 1.212f * a};
        look = P{-1.842f + 1.339f * a - .291f * sinf(a * PI), .748f - .132f * sinf(a * PI), .948f};
        vf = 41.6f + 2.4f * a;
        focus = simd_length(pos - look) - .247f + .206f * smooth((a - .16f) * 2.6f);
        defocus = .0058;
        exposure = 1.28;
    } else if (frame < 228) {
        float a = (t - 4.75f) / 4.75f;
        pos = P{2.773f + 9.77f * a, 1.54f + 6.54f * a, 9.333f + 1.327f * sinf(a * PI)};
        look = P{.062f - .821f * a, 2.213f + .211f * a, 0};
        vf = 38.37f - 5.236f * a;
        focus = simd_length(pos - look) - 1.472f;
        defocus = .0041;
    } else if (frame < 348) {
        float a = (t - 9.5f) / 5.f;
        pos = P{64.f - 43.f * a, -33.f + 21 * a, 49.5f + 31.5f * a};
        look = P{-2.f - 17 * a, -4.37f + 2.36f * a, 0};
        vf = 29.4f + 5.9f * a;
        defocus = .0019;
    } else if (frame < 438) {
        float a = (t - 14.5f) / 3.75f;
        a -= .073f * sinf(a * PI);
        pos = P{-23.338f + 20.421f * a, 2.632f + 2.013f * a * a, 4.137f + 2.934f * a};
        look = P{-28.402f + 25.72f * a, 2.749f + .492f * a, 0};
        vf = 32.4f + 6.8f * a;
        focus = 4.997f + 1.76f * a;
        defocus = .0046;
    } else if (frame < 546) {
        float a = (t - 18.25f) / 4.5f;
        pos = P{48.86f - 41.7f * a, 1.553f + 1.293f * a, 1.991f + 2.536f * a};
        look = P{1.91f + 1.014f * a, 2.42f + .579f * a, -.821f + 1.471f * a};
        vf = 8.81f + 21.8f * powf(a, 2.547f);
        focus = simd_length(pos - look) - 1.097f;
        defocus = .009;
    } else {
        float a = (t - 22.75f) / 7.25f;
        pos = P{-58.f - 97.f * a, -11.f + 30.f * a, 68.f + 86.f * a};
        look = P{-21.f - 31.f * a, -3.61f + 6.756f * a, 0};
        vf = 34.9f + 6.1f * a;
        defocus = .001;
    }
    pos.x += x;
    look.x += x;
    float movement = frame < 114                   ? .007f
                     : frame < 228                 ? .014f
                     : frame >= 438 && frame < 546 ? .009f
                                                   : .003f;
    pos.y += movement * (sinf(4.37f * t) + .387f * sinf(13.53f * t) + .19f * cosf(t * 21.36f));
    look.y += movement * (.711f * sinf(3.74f * t) + .42f * sinf(12.94f * t));
    look.z += movement * cosf(4.7f * t);
    P forward = simd_normalize(look - pos), side = simd_normalize(simd_cross(forward, Y)),
      up = simd_cross(side, forward);
    float lens = 1.f / tanf(vf * PI / 360);
    if (focus == 0) focus = simd_length(pos - look);
    u.eye = ext(pos, lens);
    u.rx = ext(side, (float)height / width);
    u.uy = ext(up, jitter * 2 / height);
    u.fw = ext(forward, r * 2 / height);
    u.train = Q{x, speed, radius, ecc};
    u.focus = Q{focus, defocus, exposure, (float)frame};
    float a0 = -speed * t / radius + .931f;
    u.poses[0] = Q{0, 0, 0, 0};
    u.poses[1] = Q{x, 0, 0, 0};
    for (int k = 0; k < 2; k++) {
        float a = a0 + k * PI * .5f, s = k ? -1 : 1;
        for (int j = 0; j < 3; j++)
            u.poses[2 + k * 6 + j] = Q{x - j * wheelbase, radius, s * .776f, a};
        float xx = cosf(a) * ecc, yy = sinf(a) * ecc, phi = -asinf(yy / rodlen);
        u.poses[5 + k * 6] = Q{x + xx, radius + yy, s * .967f, 0};
        u.poses[6 + k * 6] = Q{x + xx - wheelbase, radius + yy, s * 1.161f, phi};
        u.poses[7 + k * 6] = Q{x + xx - wheelbase + cosf(phi) * rodlen, radius, s * .995f, 0};
    }
    // The unpowered axles follow the track independently of suspension movement.
    for (int i = 0; i < auxCount; i++)
        u.poses[14 + i] = Q{x + aux[i].x, aux[i].y, 0, -speed * t / aux[i].y};
    P key = simd_normalize(P{.79f, .785f, -.43f});
    P right = simd_normalize(simd_cross(Y, key)), sup = simd_cross(key, right);
    float range = frame < 114 ? 6.f : frame >= 348 && frame < 438 ? 45 : 23;
    P target = {x - (range < 40 ? 1.f : 16.f), 2, 0};
    u.sr = ext(right / range, -simd_dot(right, target) / range);
    u.su = ext(sup / range, -simd_dot(sup, target) / range);
    u.sf = ext(-key / 102.f, .5f + simd_dot(key, target) / 102.f);
    u.lighting = ext(key, range);
    return u;
}
