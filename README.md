# Winter Mail

[Play the film](https://gokayfem.github.io/winter-mail/) · [Read the original multipass shader](winter-mail.glsl) · [Start muted](https://gokayfem.github.io/winter-mail/?autoplay=1)

A steam train crosses a high stone viaduct at blue hour. The camera begins at a crankpin and ends on the far side of the valley. The six shots run for 30 seconds at a target of 24 frames per second.

## One mathematical function

[Play the single-function version](https://gokayfem.github.io/winter-mail/function/) · [Read the GLSL](winter-mail-function.glsl) · [Usage and coordinate system](function/)

The separate function `vec3 winterMail(vec3 xyt)` computes RGB from two screen coordinates and time. It implements the six camera moves, train geometry, lighting and smoke with local math and GLSL built-ins. It requires no scene assets or previous frames.

## Original player

Click the picture or press **Space** to play with the stereo score. Drag the timeline to seek. **M** toggles sound, **F** toggles fullscreen and **Home** returns to the opening. The arrow keys move by a second. Comma and period step between frames. To open directly at the chimney close-up, visit [the nine-second mark](https://gokayfem.github.io/winter-mail/?t=9).

Use a recent browser with WebGL 2, hardware acceleration, floating-point color buffers, WebAssembly, gzip decompression and AAC playback. Playback resolution adapts to the GPU. Pausing lets the renderer spend more samples on the selected frame.

## Original multipass GLSL source

[**winter-mail.glsl**](winter-mail.glsl) contains all vertex and fragment shading in a single large `main()` with shared math and material helpers. The WebGL host compiles the same file with one pass define, plus `VERTEX` for vertex work. The file expects the scene attributes, uniforms and texture bindings in [renderer.js](renderer.js).

| Pass | What it draws |
| --- | --- |
| SHADOW | The running gear, engine and coaches as seen from the key light |
| SURFACE | Moving linkages, steel, oily reflections, stone, terrain, trees, interior surfaces and lamp optics |
| GLAZE | Streaks and reflections across the carriage windows |
| SKY | Blue hour, cirrus and the veiled moon |
| SNOW | Moving flakes and powder at the rail |
| VOLUME | Steam, chimney exhaust, headlamp scattering and mist |
| LENS | Shutter motion, contact darkening, focus and the transmitted landscape |
| BLUR | A pyramid of filtered light for the lens |
| GRADE | Depth of field, bloom, exposure and the final film curve |

The browser constructs geometry and camera poses with [scene.wasm](scene.wasm), compiled from the [C++ scene code](scene/). The geometry uses reduced tessellation for real-time playback. No movie or picture sequence is loaded.

The chimney uses a compact 3D density cache from a fluid simulation running at 240 steps per second. Four bursts per wheel turn leave the flared outlet. The cache contains gas concentrations in two overlapping grids sampled at 24 Hz. The shader lights and ray marches those volumes, shapes the condensation and carries the older plume over the carriages. The original stereo mix in `score.m4a` supplies the playback clock.

## Local development

Run the following command from the repository root and open [localhost:8000](http://localhost:8000/).

```sh
python3 -m http.server 8000
```

Edit `winter-mail.glsl` and reload to change the shader. The scene module is already built. To rebuild it after changing the C++ code, use Clang with a wasm32 target and Zig 0.13 on your path, then run `bash scene/build.sh`.

## Citation

If you use this repository in your work, please cite it using the BibTeX below or the [citation metadata](CITATION.cff). Please also cite any third-party work you use.

Repository maintained by [Gökay Aydoğan](https://www.researchgate.net/profile/Goekay-Aydogan-2) at [fal.ai](https://fal.ai) ([ORCID](https://orcid.org/0000-0002-2343-9433) · [gokay@fal.ai](mailto:gokay@fal.ai)).

<details>
<summary>📚 <i>BibTeX</i></summary>

```bibtex
@misc{aydogan2026wintermail,
  author       = {Gökay Aydoğan},
  title        = {{Winter Mail}},
  year         = {2026},
  howpublished = {\url{https://github.com/gokayfem/winter-mail}},
  note         = {GitHub repository, fal.ai},
  url          = {https://github.com/gokayfem/winter-mail}
}
```

</details>
