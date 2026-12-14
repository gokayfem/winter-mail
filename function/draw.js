// This host has one job. Evaluate the same function once for each pixel.
// No geometry, textures, offscreen buffers, frame history or other passes.
export async function createRenderer(canvas, progress) {
  const gl = canvas.getContext("webgl2", { antialias: false, alpha: false, depth: false });
  if (!gl) throw new Error("This demo needs a browser with WebGL 2.");
  const response = await fetch(new URL("../winter-mail-function.glsl", import.meta.url));
  if (!response.ok) throw new Error("Could not fetch the GLSL function.");
  const source = await response.text();
  progress("Compiling winterMail(x, y, t)");

  // WebGL requires a vertex entry point. This covers the screen with one
  // triangle using only vertex indices. It carries no scene information.
  const vertex = `#version 300 es
void main() {
    gl_Position = vec4(gl_VertexID == 1 ? 3. : -1., gl_VertexID == 2 ? 3. : -1., 0., 1.);
}`;

  // The GLSL file itself is inserted verbatim. Only this adapter has access
  // to gl_FragCoord and the clock. It runs after the function is defined.
  const fragment = `#version 300 es
precision highp float;
precision highp int;
${source}
out vec4 rgba;
uniform vec3 view;
void main() {
    vec2 xy = (gl_FragCoord.xy - 0.5 * view.xy) / view.y;
    rgba = vec4(winterMail(vec3(xy, view.z)), 1.0);
}`;

  const program = gl.createProgram();
  for (const [stage, code] of [
    [gl.VERTEX_SHADER, vertex],
    [gl.FRAGMENT_SHADER, fragment],
  ]) {
    const shader = gl.createShader(stage);
    gl.shaderSource(shader, code);
    gl.compileShader(shader);
    gl.attachShader(program, shader);
    gl.deleteShader(shader);
  }
  gl.linkProgram(program);
  const parallel = gl.getExtension("KHR_parallel_shader_compile");
  while (parallel && !gl.getProgramParameter(program, parallel.COMPLETION_STATUS_KHR)) {
    await new Promise((resolve) => requestAnimationFrame(resolve));
  }
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) {
    const messages = gl.getAttachedShaders(program).map((s) => gl.getShaderInfoLog(s));
    throw new Error(messages.join(" ") + gl.getProgramInfoLog(program));
  }
  gl.useProgram(program);
  const view = gl.getUniformLocation(program, "view");
  gl.disable(gl.DITHER);
  return {
    render(seconds, width) {
      const height = (width * 9) / 16;
      if (canvas.width !== width) {
        canvas.width = width;
        canvas.height = height;
        gl.viewport(0, 0, width, height);
      }
      gl.uniform3f(view, width, height, seconds);
      gl.drawArrays(gl.TRIANGLES, 0, 3);
    },
  };
}
