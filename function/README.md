# Winter Mail in one function

[Play](https://gokayfem.github.io/winter-mail/function/) · [See the chimney at 7.6 seconds](https://gokayfem.github.io/winter-mail/function/?t=7.6) · [Read the function](../winter-mail-function.glsl) · [Raw GLSL](https://raw.githubusercontent.com/gokayfem/winter-mail/main/winter-mail-function.glsl)

```glsl
vec3 winterMail(vec3 xyt)
```

The input is one point in space and time. The first two components are screen coordinates in units of image height, centred at the optical axis, with positive y up. The third is time in seconds. The function returns display RGB in the unit cube. For the original 16:9 framing the domain is

```text
[-8/9, 8/9] × [-1/2, 1/2] × [0, 30)  →  [0, 1]³
```

There is one function definition and one return statement. The function uses local variables, bounded loops, piecewise formulas and GLSL built-ins. It reads no global variables, images, buffers, textures, derivatives or prior frames. Evaluate points in any order.

The function traces the camera ray through analytic solids, solves the connecting rod and crosshead positions, casts a shadow ray and integrates a time-varying exhaust field. The plume rises from the stack and rolls into the train's wake with four pulses per driving wheel turn. This is a new procedural rendering of the six shots. Materials, snow, foliage and smoke differ from the [original multipass film](../).

## Use it in a fragment shader

Use GLSL ES 3.00 with high precision floats and integers. Paste [winter-mail-function.glsl](../winter-mail-function.glsl) unmodified above your entry point. For a Shadertoy Image tab set all four channels to None and append this adapter.

```glsl
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 xy = (fragCoord - 0.5 * iResolution.xy) / iResolution.y;
    fragColor = vec4(winterMail(vec3(xy, iTime)), 1.0);
}
```

The browser [draw code](draw.js) passes the same three coordinates through the WebGL entry point. Each frame consists of one full-screen triangle and one function evaluation per pixel. The [player](player.js) chooses the display size and supplies time from the original soundtrack. The function can run without audio.

For local playback run `python3 -m http.server 8000` from the repository root and open [localhost:8000/function/](http://localhost:8000/function/).
