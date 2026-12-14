// Winter Mail • WebGL 2 host. All rendering stages use winter-mail.glsl.
const passes = ["SHADOW", "SURFACE", "GLAZE", "SKY", "VOLUME", "SNOW", "LENS", "BLUR", "GRADE"];
const sleepFrame = () => new Promise((resolve) => requestAnimationFrame(resolve));
async function asset(path) {
  const res = await fetch(new URL(path, import.meta.url));
  if (!res.ok) throw Error(path + " returned " + res.status);
  return res;
}
async function field() {
  const response = await asset("density.bin");
  const reader = response.body.pipeThrough(new DecompressionStream("gzip")).getReader();
  const result = new Uint8Array(516 * (38 * 34 * 22 + 32 * 28 * 20));
  let offset = 0;
  for (;;) {
    const { value, done } = await reader.read();
    if (done) break;
    result.set(value, offset);
    offset += value.length;
  }
  if (offset !== result.length) throw Error("Incomplete exhaust field");
  return result;
}
function programs(gl, source) {
  const parallel = gl.getExtension("KHR_parallel_shader_compile");
  const all = {};
  for (const name of passes) {
    const id = gl.createProgram();
    for (const type of [gl.VERTEX_SHADER, gl.FRAGMENT_SHADER]) {
      const shader = gl.createShader(type);
      const prefix =
        "#version 300 es\n#define " + name + (type === gl.VERTEX_SHADER ? "\n#define VERTEX" : "");
      gl.shaderSource(shader, source.replace("#version 300 es", prefix));
      gl.compileShader(shader);
      gl.attachShader(id, shader);
      gl.deleteShader(shader);
    }
    gl.linkProgram(id);
    all[name] = id;
  }
  return async () => {
    for (const [name, id] of Object.entries(all)) {
      while (parallel && !gl.getProgramParameter(id, parallel.COMPLETION_STATUS_KHR))
        await sleepFrame();
      if (!gl.getProgramParameter(id, gl.LINK_STATUS)) {
        throw Error(
          name +
            " " +
            gl.getProgramInfoLog(id) +
            " " +
            gl
              .getAttachedShaders(id)
              .map((sh) => gl.getShaderInfoLog(sh))
              .join("\n"),
        );
      }
      const index = gl.getUniformBlockIndex(id, "Shot");
      if (index !== gl.INVALID_INDEX) gl.uniformBlockBinding(id, index, 0);
      const units = {};
      for (let i = 0; i < gl.getProgramParameter(id, gl.ACTIVE_UNIFORMS); i++) {
        const { type, name } = gl.getActiveUniform(id, i);
        if ([gl.SAMPLER_2D, gl.SAMPLER_2D_SHADOW, gl.SAMPLER_3D].includes(type)) {
          units[name] = [
            gl.getUniformLocation(id, name),
            type === gl.SAMPLER_3D ? gl.TEXTURE_3D : gl.TEXTURE_2D,
          ];
        }
      }
      all[name] = (maps = {}) => {
        gl.useProgram(id);
        let i = 0;
        for (const [name, [loc, target]] of Object.entries(units)) {
          if (!maps[name]) throw Error("Missing map " + name);
          gl.activeTexture(gl.TEXTURE0 + i);
          gl.bindTexture(target, maps[name]);
          gl.uniform1i(loc, i++);
        }
      };
    }
    return all;
  };
}
// Partition static triangles spatially. The engine moves independently so its
// geometry stays together. Keep conservative bounds around large triangles.
function partition(v, indices, spacing) {
  const bins = new Map();
  const keys = new Uint32Array(indices.length / 3);
  for (let i = 0; i < indices.length; i += 3) {
    const j = indices[i] * 8;
    const key = (Math.floor(v[j + 2] / spacing) + 512) * 1024 + Math.floor(v[j] / spacing) + 512;
    keys[i / 3] = key;
    let box = bins.get(key);
    if (!box) {
      box = { n: 0, lo: [1e6, 1e6, 1e6], hi: [-1e6, -1e6, -1e6] };
      bins.set(key, box);
    }
    box.n += 3;
    for (let c = i; c < i + 3; c++) {
      const p = indices[c] * 8;
      for (let a = 0; a < 3; a++) {
        box.lo[a] = Math.min(box.lo[a], v[p + a]);
        box.hi[a] = Math.max(box.hi[a], v[p + a]);
      }
    }
  }
  const sorted = Array.from(bins.keys())
    .sort((a, b) => a - b)
    .map((k) => bins.get(k));
  let start = 0;
  for (const box of sorted) {
    box.head = start;
    box.start = start;
    start += box.n;
    box.mid = box.lo.map((a, i) => (a + box.hi[i]) * 0.5);
    box.half = box.lo.map((a, i) => (box.hi[i] - a) * 0.5 + 0.25);
  }
  const ordered = new Uint32Array(indices.length);
  for (let i = 0; i < indices.length; i += 3) {
    const box = bins.get(keys[i / 3]);
    ordered[box.head++] = indices[i];
    ordered[box.head++] = indices[i + 1];
    ordered[box.head++] = indices[i + 2];
  }
  return [ordered, sorted];
}
function planes(u) {
  return [1, -1, 2, -2].map((axis) =>
    [0, 1, 2].map(
      (k) =>
        1.027 * u[16 + k] +
        u[7] * Math.sign(axis) * (Math.abs(axis) === 1 ? u[11] * u[8 + k] : u[12 + k]),
    ),
  );
}
function visible(box, u, frustum) {
  const a = box.mid,
    b = box.half,
    x = a[0] - u[4],
    y = a[1] - u[5],
    z = a[2] - u[6];
  for (const n of frustum)
    if (
      x * n[0] +
        y * n[1] +
        z * n[2] +
        b[0] * Math.abs(n[0]) +
        b[1] * Math.abs(n[1]) +
        b[2] * Math.abs(n[2]) <
      0
    )
      return false;
  return true;
}
// Positions remain 32-bit for rail contact. Pack normals, material and part
// into eight bytes so that the forest and the crags fit on smaller GPUs.
function mesh(gl, vertices, indices, step, multi) {
  let boxes;
  if (step) [indices, boxes] = partition(vertices, indices, step);
  const vao = gl.createVertexArray();
  gl.bindVertexArray(vao);
  const count = vertices.length / 8;
  const bytes = new ArrayBuffer(count * 20),
    packed = new Float32Array(bytes),
    normal = new Int8Array(bytes),
    aux = new Int16Array(bytes);
  const tags = new Uint16Array(vertices.buffer, vertices.byteOffset);
  for (let i = 0; i < count; i++) {
    const j = i * 8,
      k = i * 20;
    for (let q = 0; q < 3; q++) {
      packed[i * 5 + q] = vertices[j + q];
      normal[k + 12 + q] = Math.round(vertices[j + 3 + q] * 127);
    }
    normal[k + 16] = tags[i * 16 + 12];
    normal[k + 17] = tags[i * 16 + 13];
    aux[i * 10 + 9] = Math.round(vertices[j + 7] * 4096);
  }
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
  gl.bufferData(gl.ARRAY_BUFFER, bytes, gl.STATIC_DRAW);
  gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, gl.createBuffer());
  gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, indices, gl.STATIC_DRAW);
  gl.vertexAttribPointer(0, 3, gl.FLOAT, false, 20, 0);
  gl.vertexAttribPointer(1, 3, gl.BYTE, true, 20, 12);
  gl.vertexAttribPointer(2, 2, gl.UNSIGNED_BYTE, false, 20, 16);
  gl.vertexAttribPointer(3, 1, gl.SHORT, false, 20, 18);
  for (let j = 0; j < 4; j++) gl.enableVertexAttribArray(j);
  gl.bindVertexArray(null);
  const length = indices.length;
  const spans = new Int32Array(boxes?.length || 0),
    offsets = new Int32Array(spans.length);
  return (u, frustum) => {
    gl.bindVertexArray(vao);
    if (!boxes) {
      gl.drawElements(gl.TRIANGLES, length, gl.UNSIGNED_INT, 0);
      return;
    }
    let n = 0,
      end = -1;
    for (const box of boxes) {
      if (!visible(box, u, frustum)) continue;
      if (box.start === end) spans[n - 1] += box.n;
      else {
        offsets[n] = box.start * 4;
        spans[n++] = box.n;
      }
      end = box.start + box.n;
    }
    if (multi && n)
      multi.multiDrawElementsWEBGL(gl.TRIANGLES, spans, 0, gl.UNSIGNED_INT, offsets, 0, n);
    else
      for (let i = 0; i < n; i++)
        gl.drawElements(gl.TRIANGLES, spans[i], gl.UNSIGNED_INT, offsets[i]);
  };
}
function randomTexture() {
  const tex = new Uint8Array(96 * 96 * 96 * 4);
  for (let j = 0; j < tex.length; j++) {
    let k = j + 512;
    k = Math.imul(k ^ (k >>> 16), 0x7feb352d);
    k = Math.imul(k ^ (k >>> 15), 0x846ca68b);
    tex[j] = (((k ^ (k >>> 16)) >>> 0) * 255.99) / 4294967296;
  }
  return tex;
}
export async function createRenderer(canvas, progress = () => {}) {
  const gl = canvas.getContext("webgl2", {
    antialias: false,
    alpha: false,
    depth: false,
    preserveDrawingBuffer: true,
    powerPreference: "high-performance",
  });
  if (
    !gl ||
    !(gl.getExtension("EXT_color_buffer_float") || gl.getExtension("EXT_color_buffer_half_float"))
  )
    throw Error("This film needs hardware-accelerated WebGL 2 and floating-point render targets.");
  gl.pixelStorei(gl.UNPACK_ALIGNMENT, 1);
  const multi = gl.getExtension("WEBGL_multi_draw");
  const draws = Array.from({ length: 8 }, () => []);
  let api;
  const env = {
    sinf: Math.sin,
    cosf: Math.cos,
    powf: Math.pow,
    tanf: Math.tan,
    asinf: Math.asin,
    expf: Math.exp,
    fmodf: (a, b) => a % b,
    upload(kind, v, vc, i, ic) {
      const memory = api.memory.buffer;
      draws[kind].push(
        mesh(
          gl,
          new Float32Array(memory, v, vc * 8),
          new Uint32Array(memory, i, ic),
          [0, 0, 26, 29, 64, 312, 54, 0][kind],
          multi,
        ),
      );
    },
  };
  const plume = field();
  const sceneLoad = asset("scene.wasm")
    .then((r) => r.arrayBuffer())
    .then((w) => WebAssembly.instantiate(w, { env }));
  progress("Compiling the shader");
  const getStages = programs(gl, await (await asset("winter-mail.glsl")).text());
  api = (await sceneLoad).instance.exports;
  progress("Building the valley");
  await sleepFrame();
  const woodland = api.build();
  const shot = gl.createBuffer();
  gl.bindBuffer(gl.UNIFORM_BUFFER, shot);
  gl.bufferData(gl.UNIFORM_BUFFER, 1520, gl.DYNAMIC_DRAW);
  gl.bindBufferBase(gl.UNIFORM_BUFFER, 0, shot);
  const T = gl.TEXTURE_2D,
    V = gl.TEXTURE_3D;
  function texture(w, h, fmt, z = 0, repeat = false) {
    const tex = gl.createTexture(),
      type = z ? V : T;
    gl.bindTexture(type, tex);
    for (const p of [gl.TEXTURE_MIN_FILTER, gl.TEXTURE_MAG_FILTER])
      gl.texParameteri(type, p, gl.LINEAR);
    for (const p of [gl.TEXTURE_WRAP_S, gl.TEXTURE_WRAP_T, gl.TEXTURE_WRAP_R])
      gl.texParameteri(type, p, repeat ? gl.REPEAT : gl.CLAMP_TO_EDGE);
    if (z) gl.texStorage3D(type, 1, fmt, w, h, z);
    else gl.texStorage2D(type, 1, fmt, w, h);
    return tex;
  }
  const woodAO = texture(1536, 1536, gl.R8);
  gl.texSubImage2D(
    T,
    0,
    0,
    0,
    1536,
    1536,
    gl.RED,
    gl.UNSIGNED_BYTE,
    new Uint8Array(api.memory.buffer, woodland, 1536 * 1536),
  );
  const tex = texture(96, 96, gl.RGBA8, 96, true);
  gl.texSubImage3D(V, 0, 0, 0, 0, 96, 96, 96, gl.RGBA, gl.UNSIGNED_BYTE, randomTexture());
  const fineGas = texture(32, 28, gl.R8, 20),
    coarseGas = texture(38, 34, gl.R8, 22);
  const shadowSize = 1536;
  const depth = texture(shadowSize, shadowSize, gl.DEPTH_COMPONENT24);
  gl.texParameteri(T, gl.TEXTURE_COMPARE_MODE, gl.COMPARE_REF_TO_TEXTURE);
  gl.texParameteri(T, gl.TEXTURE_COMPARE_FUNC, gl.LEQUAL);
  const shadowFB = gl.createFramebuffer();
  gl.bindFramebuffer(gl.FRAMEBUFFER, shadowFB);
  gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.DEPTH_ATTACHMENT, T, depth, 0);
  gl.drawBuffers([gl.NONE]);
  gl.readBuffer(gl.NONE);
  const check = () => {
    if (gl.checkFramebufferStatus(gl.FRAMEBUFFER) !== gl.FRAMEBUFFER_COMPLETE)
      throw Error("Incomplete WebGL target");
  };
  check();
  const targets = [];
  function target(w, h, z = false, dual = false) {
    const fb = gl.createFramebuffer(),
      color = texture(w, h, gl.RGBA16F);
    gl.bindFramebuffer(gl.FRAMEBUFFER, fb);
    gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, T, color, 0);
    let hint, depthBuffer;
    if (dual || z) {
      hint = texture(w, h, z ? gl.RG16F : gl.R16F);
      gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT1, T, hint, 0);
      gl.drawBuffers([gl.COLOR_ATTACHMENT0, gl.COLOR_ATTACHMENT1]);
    }
    if (z) {
      depthBuffer = gl.createRenderbuffer();
      gl.bindRenderbuffer(gl.RENDERBUFFER, depthBuffer);
      gl.renderbufferStorage(gl.RENDERBUFFER, gl.DEPTH_COMPONENT24, w, h);
      gl.framebufferRenderbuffer(gl.FRAMEBUFFER, gl.DEPTH_ATTACHMENT, gl.RENDERBUFFER, depthBuffer);
    }
    check();
    const obj = {
      color,
      hint,
      bind() {
        gl.bindFramebuffer(gl.FRAMEBUFFER, fb);
        gl.viewport(0, 0, w, h);
      },
      release() {
        gl.deleteFramebuffer(fb);
        gl.deleteTexture(color);
        if (hint) gl.deleteTexture(hint);
        if (z) gl.deleteRenderbuffer(depthBuffer);
      },
    };
    targets.push(obj);
    return obj;
  }
  let width, height, world, fog, film, layers, ms;
  const allowMS = [gl.RGBA16F, gl.RG16F, gl.DEPTH_COMPONENT24].every((fmt) =>
    gl.getInternalformatParameter(gl.RENDERBUFFER, fmt, gl.SAMPLES).includes(4),
  );
  function multisample(w, h) {
    const fb = gl.createFramebuffer();
    gl.bindFramebuffer(gl.FRAMEBUFFER, fb);
    const attachments = [
      [gl.COLOR_ATTACHMENT0, gl.RGBA16F],
      [gl.COLOR_ATTACHMENT1, gl.RG16F],
      [gl.DEPTH_ATTACHMENT, gl.DEPTH_COMPONENT24],
    ];
    const buffers = attachments.map(([attachment, fmt]) => {
      let buffer = gl.createRenderbuffer();
      gl.bindRenderbuffer(gl.RENDERBUFFER, buffer);
      gl.renderbufferStorageMultisample(gl.RENDERBUFFER, 4, fmt, w, h);
      gl.framebufferRenderbuffer(gl.FRAMEBUFFER, attachment, gl.RENDERBUFFER, buffer);
      return buffer;
    });
    check();
    const obj = {
      bind() {
        gl.bindFramebuffer(gl.FRAMEBUFFER, fb);
        gl.viewport(0, 0, w, h);
      },
      release() {
        gl.deleteFramebuffer(fb);
        buffers.forEach((x) => gl.deleteRenderbuffer(x));
      },
      resolve() {
        world.bind();
        gl.bindFramebuffer(gl.READ_FRAMEBUFFER, fb);
        for (let i = 0; i < 2; i++) {
          gl.readBuffer(gl.COLOR_ATTACHMENT0 + i);
          gl.drawBuffers(i ? [gl.NONE, gl.COLOR_ATTACHMENT1] : [gl.COLOR_ATTACHMENT0, gl.NONE]);
          gl.blitFramebuffer(0, 0, w, h, 0, 0, w, h, gl.COLOR_BUFFER_BIT, gl.NEAREST);
        }
      },
    };
    targets.push(obj);
    return obj;
  }
  function size(w) {
    if (width === w) return;
    for (const t of targets) t.release();
    targets.length = 0;
    width = canvas.width = w;
    height = canvas.height = (w * 9) / 16;
    world = target(w, height, true);
    ms = allowMS && w >= 960 ? multisample(w, height) : null;
    fog = target(w / 2, height / 2, false, true);
    film = target(w, height);
    layers = Array.from({ length: 6 }, (_, i) => target(w >> (i + 1), height >> (i + 1)));
  }
  progress("Preparing the exhaust");
  const [gasData, stage] = await Promise.all([plume, getStages()]);
  let prior = -1;
  function updateGas(f) {
    if (f === prior || f < 114 || (f >= 348 && f < 438)) return;
    const a = 38 * 34 * 22,
      b = 32 * 28 * 20,
      at = (f - (f < 348 ? 114 : 204)) * (a + b);
    gl.activeTexture(gl.TEXTURE0);
    gl.bindTexture(V, coarseGas);
    gl.texSubImage3D(V, 0, 0, 0, 0, 38, 34, 22, gl.RED, gl.UNSIGNED_BYTE, gasData, at);
    gl.bindTexture(V, fineGas);
    gl.texSubImage3D(V, 0, 0, 0, 0, 32, 28, 20, gl.RED, gl.UNSIGNED_BYTE, gasData, at + a);
    prior = f;
  }
  function screen(pass, maps) {
    gl.bindVertexArray(null);
    stage[pass](maps);
    gl.drawArrays(gl.TRIANGLES, 0, 3);
  }
  gl.depthFunc(gl.LEQUAL);
  function render(frame, w = 1280, samples = 1) {
    size(w);
    updateGas(frame);
    for (let s = 0; s < samples; s++) {
      const u = new Float32Array(
        api.memory.buffer,
        api.camera(width, height, frame, s, samples),
        380,
      );
      const view = planes(u);
      const draw = (k) => {
        for (const run of draws[k]) run(u, view);
      };
      gl.bufferSubData(gl.UNIFORM_BUFFER, 0, u);
      gl.bindFramebuffer(gl.FRAMEBUFFER, shadowFB);
      gl.viewport(0, 0, shadowSize, shadowSize);
      gl.depthMask(true);
      gl.enable(gl.DEPTH_TEST);
      gl.clear(gl.DEPTH_BUFFER_BIT);
      gl.enable(gl.POLYGON_OFFSET_FILL);
      gl.polygonOffset(1.34, 12);
      stage.SHADOW();
      draw(0);
      if (frame >= 114) draw(1);
      gl.disable(gl.POLYGON_OFFSET_FILL);
      (ms || world).bind();
      gl.drawBuffers([gl.COLOR_ATTACHMENT0, gl.COLOR_ATTACHMENT1]);
      gl.clear(gl.DEPTH_BUFFER_BIT | gl.COLOR_BUFFER_BIT);
      stage.SURFACE({ tex, depth, woodAO });
      draw(0);
      draw(2);
      if (frame >= 114) {
        draw(1);
        draw(3);
      }
      draw(4);
      draw(6);
      draw(5);
      gl.drawBuffers([gl.COLOR_ATTACHMENT0, gl.NONE]);
      screen("SKY", { tex });
      gl.depthMask(false);
      gl.blendFuncSeparate(gl.ONE, gl.ONE_MINUS_SRC_ALPHA, gl.ZERO, gl.ONE);
      if (frame >= 114) {
        gl.enable(gl.BLEND);
        stage.GLAZE({ tex });
        draw(7);
        gl.disable(gl.BLEND);
      }

      gl.enable(gl.BLEND);
      gl.enable(gl.DEPTH_TEST);
      gl.bindVertexArray(null);
      stage.SNOW();
      gl.drawArraysInstanced(
        gl.TRIANGLES,
        0,
        6,
        frame < 228 || (frame >= 438 && frame < 546) ? 27024 : 26346,
      );
      gl.disable(gl.BLEND);
      gl.disable(gl.DEPTH_TEST);
      if (ms) ms.resolve();
      fog.bind();
      screen("VOLUME", { tex, coarseGas, fineGas, world: world.color });
      film.bind();
      if (s) {
        gl.enable(gl.BLEND);
        gl.blendFunc(gl.ONE, gl.ONE);
      }
      screen("LENS", {
        scene: world.color,
        volume: fog.color,
        depthHint: fog.hint,
        velocity: world.hint,
      });
      gl.disable(gl.BLEND);
    }
    const bloom = { base: film.color };
    let t = film.color;
    for (const [i, layer] of layers.entries()) {
      layer.bind();
      screen("BLUR", { t });
      t = layer.color;
      bloom["t" + (i + 1)] = t;
    }
    gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    gl.viewport(0, 0, width, height);
    screen("GRADE", bloom);
  }
  return { render, gl, allowMS };
}
