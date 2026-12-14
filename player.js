import { createRenderer } from "./renderer.js";
const qs = (sel) => document.querySelector(sel);
const main = qs("main"),
  canvas = qs("canvas"),
  audio = qs("audio"),
  slider = qs("input");
const play = qs("#play"),
  mute = qs("#sound"),
  full = qs("#full"),
  status = qs("#status");
const options = new URLSearchParams(location.search);
const mobile = matchMedia("(pointer: coarse)").matches;
const rate = 24,
  last = 719,
  duration = 30;
const levels = mobile ? [544, 672, 832] : [672, 832, 960, 1120, 1280, 1440];
let level = mobile ? 1 : 4;
let renderer,
  frame = -1,
  current = 0,
  playing = false,
  scrub = false,
  resume = false,
  raf = 0,
  hide,
  refine,
  seekRequest;
let drops = 0,
  observations = 0;
const formatted = (t) => "0:" + String(Math.floor(t)).padStart(2, "0");
function updateUI() {
  const text = formatted(current);
  if (qs("output").value !== text) qs("output").value = text;
  if (!scrub) slider.value = current;
  slider.style.setProperty("--progress", (current / duration) * 100 + "%");
  slider.setAttribute("aria-valuetext", text + " of 0:30");
}
function wake() {
  clearTimeout(hide);
  main.classList.remove("faded");
  if (playing && !scrub) hide = setTimeout(() => main.classList.add("faded"), 1650);
}
function label(button, text, key) {
  button.setAttribute("aria-label", text);
  button.title = text + " (" + key + ")";
}
function setPlaying(on) {
  playing = on;
  main.classList.toggle("playing", on);
  label(play, on ? "Pause" : current >= duration ? "Replay" : "Play", "Space");
  wake();
}
function draw(t, polish = false) {
  current = Math.max(0, Math.min(t, duration));
  const n = Math.min(last, Math.floor(current * rate));
  if (n !== frame || polish) {
    if (playing && frame >= 0 && n > frame) {
      drops += n - frame - 1;
      observations += n - frame;
      if (observations >= 36) {
        if (drops >= 4 && level > 0) level--;
        drops = observations = 0;
      }
    }
    const w = polish ? (mobile ? 960 : 1600) : levels[level];
    renderer.render(n, w, polish ? (mobile ? 2 : 4) : 1);
    frame = n;
  }
  updateUI();
}
function rest() {
  clearTimeout(refine);
  refine = setTimeout(() => {
    if (!playing && !scrub) draw(current, true);
  }, 180);
}
function tick() {
  if (!playing) return;
  draw(audio.currentTime);
  raf = requestAnimationFrame(tick);
}
function pause() {
  cancelAnimationFrame(raf);
  audio.pause();
  setPlaying(false);
  rest();
}
async function start() {
  if (!renderer || playing) return;
  if (current >= duration) seek(0);
  clearTimeout(refine);
  drops = observations = 0;
  setPlaying(true);
  try {
    await audio.play();
    if (playing) tick();
  } catch (err) {
    if (err.name === "AbortError") return;
    pause();
    if (err.name !== "NotAllowedError")
      fail(Error("The soundtrack could not play. Reload the page to try again."));
  }
}
function seek(t) {
  const time = Math.min(duration, Math.max(0, t));
  audio.currentTime = time;
  if (!playing) draw(time);
  drops = observations = 0;
  if (!playing && !scrub) rest();
  wake();
}
function toggle() {
  if (playing) pause();
  else start();
}
function sound(off) {
  audio.muted = off;
  mute.classList.toggle("muted", off);
  label(mute, off ? "Unmute" : "Mute", "M");
}
function fullscreen() {
  if (!document.fullscreenEnabled) return;
  (document.fullscreenElement ? document.exitFullscreen() : main.requestFullscreen()).catch(() => {});
}
function fail(err) {
  console.error(err);
  status.hidden = false;
  status.classList.add("error");
  status.querySelector("strong").textContent = err.message;
}
function controls() {
  qs(".bar").hidden = false;
  if (!document.fullscreenEnabled) full.hidden = true;
  play.onclick = toggle;
  canvas.onclick = toggle;
  main.addEventListener("pointermove", wake, { passive: true });
  main.addEventListener("focusin", wake);
  mute.onclick = () => sound(!audio.muted);
  full.onclick = fullscreen;
  document.onfullscreenchange = () =>
    label(full, document.fullscreenElement ? "Exit fullscreen" : "Enter fullscreen", "F");
  slider.addEventListener("pointerdown", (e) => {
    scrub = true;
    resume = playing;
    if (playing) pause();
    slider.setPointerCapture(e.pointerId);
  });
  slider.addEventListener("input", () => {
    cancelAnimationFrame(seekRequest);
    const t = Number(slider.value);
    seekRequest = requestAnimationFrame(() => seek(t));
  });
  slider.addEventListener("lostpointercapture", () => {
    if (!scrub) return;
    cancelAnimationFrame(seekRequest);
    scrub = false;
    seek(Number(slider.value));
    if (resume && current < duration) start();
  });
  audio.addEventListener("ended", () => {
    if (scrub) return;
    cancelAnimationFrame(raf);
    draw(duration);
    setPlaying(false);
    rest();
  });
  document.addEventListener("visibilitychange", () => {
    if (document.hidden && playing) pause();
  });
  document.addEventListener("keydown", (e) => {
    if (e.ctrlKey || e.altKey || e.metaKey) return;
    if (e.key === "Enter" || e.code === "Space") {
      if (e.target.matches("button,a")) return;
      toggle();
    } else
      switch (e.key.toLowerCase()) {
        case "f":
          fullscreen();
          break;
        case "m":
          sound(!audio.muted);
          break;
        case "home":
          seek(0);
          break;
        case "end":
          pause();
          seek(duration);
          break;
        case "arrowright":
          seek(current + 1);
          break;
        case "arrowleft":
          seek(current - 1);
          break;
        case ",":
          pause();
          seek(Math.max(0, frame - 1) / rate);
          break;
        case ".":
          pause();
          seek((frame + 1) / rate);
          break;
        default:
          return;
      }
    e.preventDefault();
    wake();
  });
}
// Make seeking independent of byte-range support on the static host.
async function soundtrack() {
  const response = await fetch(new URL("score.m4a", import.meta.url));
  if (!response.ok) throw Error("Could not fetch the soundtrack.");
  const bytes = await response.arrayBuffer();
  const url = URL.createObjectURL(new Blob([bytes], { type: "audio/mp4" }));
  return new Promise((resolve, reject) => {
    audio.addEventListener("loadedmetadata", resolve, { once: true });
    audio.addEventListener(
      "error",
      () => reject(Error("This browser could not read the AAC soundtrack.")),
      { once: true },
    );
    audio.src = url;
    audio.load();
  });
}
try {
  canvas.addEventListener("webglcontextlost", (e) => {
    e.preventDefault();
    pause();
    clearTimeout(refine);
    fail(Error("The graphics device disconnected. Reload to restart the film."));
  });
  [renderer] = await Promise.all([
    createRenderer(canvas, (label) => {
      status.querySelector("strong").textContent = label;
    }),
    soundtrack(),
  ]);
  const auto = options.get("autoplay") === "1";
  sound(auto || options.get("muted") === "1");
  const offset = Math.max(0, Math.min(30, Number(options.get("t")) || 0));
  if (offset) audio.currentTime = offset;
  draw(offset, !auto);
  status.hidden = true;
  controls();
  if (auto) start();
} catch (e) {
  fail(e);
}
