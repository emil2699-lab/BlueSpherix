"use client";

import { useLayoutEffect, useRef, type RefObject } from "react";

type Pose = { width: number; height: number; neck: number; sweep: number; room: number; button: number; scaleX: number; scaleY: number; reflection: number };
type GlassSnapshot = { canvas: HTMLCanvasElement; left: number; top: number; width: number; height: number; light: boolean };
const CLOSED: Pose = { width: 0, height: 0, neck: 0, sweep: 0, room: 0, button: 0, scaleX: 1, scaleY: 1, reflection: .07 };
const OPEN: Pose = { ...CLOSED, width: 1, height: 1, room: 1, button: 1, reflection: .93 };
const duration = 580;
const foldEnd = .69;
const clamp = (value: number) => Math.max(0, Math.min(1, value));
const mix = (a: number, b: number, t: number) => a + (b - a) * t;
function ease(t: number, start: number, end: number) {
  const x = clamp((t - start) / (end - start));
  return x * x * (3 - 2 * x);
}
function pulse(t: number, start: number, peak: number, end: number) {
  return ease(t, start, peak) * (1 - ease(t, peak, end));
}

function poseAt(from: Pose, open: boolean, panelHeight: number, t: number): Pose {
  const to = open ? OPEN : CLOSED;
  const curl = pulse(t, 0, .30, .62);
  const stretch = open ? pulse(t, .55, .70, .84) : pulse(t, .59, .75, .87);
  const recoil = pulse(t, .82, .90, 1);
  const relax = ease(t, 0, .34);
  return {
    width: mix(from.width, to.width, open ? ease(t, .03, .63) : ease(t, 0, .62)),
    height: mix(from.height, to.height, open ? ease(t, 0, .60) : ease(t, .06, .62)),
    neck: Math.min(.92, from.neck * (1 - relax) + .85 * curl),
    sweep: mix(from.sweep, 0, ease(t, 0, .40)) + (open ? -.42 : 1) * curl,
    room: mix(from.room, to.room, ease(t, .018, .72)),
    button: mix(from.button, to.button, ease(t, 0, .57)),
    scaleX: mix(from.scaleX, 1, relax) + (open ? .07 : .18) * stretch - (open ? .014 : .035) * recoil,
    scaleY: mix(from.scaleY, 1, relax) + (open ? 9 / panelHeight : .18) * stretch - (open ? 2 / panelHeight : .035) * recoil,
    reflection: mix(from.reflection, to.reflection, ease(t, 0, foldEnd)),
  };
}

function paintFold(ctx: CanvasRenderingContext2D, pose: Pose, w: number, h: number, button: number, light: boolean, snapshot?: GlassSnapshot) {
  const width = mix(button, w, pose.width);
  const height = mix(button, h, pose.height);
  const topWidth = mix(width, button, pose.neck);
  const radius = Math.min(mix(18, 36, clamp(pose.width)), width * .42, height * .48);
  const lip = Math.min(topWidth * .42, radius);
  const drift = pose.sweep * Math.min(19, (height - button) * .18);
  const neckY = Math.max(lip, height * .27);
  const sideX = width + drift;
  const sideY = height - radius;
  const outline = new Path2D();
  outline.moveTo(lip, 0);
  outline.lineTo(topWidth - lip, 0);
  outline.quadraticCurveTo(topWidth, 0, topWidth, lip);
  outline.bezierCurveTo(topWidth, neckY, sideX, height * .49, sideX, sideY);
  outline.quadraticCurveTo(sideX, height, sideX - radius, height);
  outline.lineTo(drift + radius, height);
  outline.quadraticCurveTo(drift, height, drift, sideY);
  outline.bezierCurveTo(drift, height * .56, 0, neckY, 0, lip);
  outline.quadraticCurveTo(0, 0, lip, 0);
  outline.closePath();

  ctx.save();
  ctx.clip(outline);
  if (snapshot) {
    const scaleX = width / w;
    const scaleY = height / h;
    ctx.globalAlpha = .98;
    ctx.drawImage(snapshot.canvas,
      snapshot.left * scaleX, snapshot.top * scaleY,
      snapshot.width * scaleX, snapshot.height * scaleY);
    const glaze = ctx.createLinearGradient(0, 0, width, height);
    glaze.addColorStop(0, light ? "rgba(255,255,255,.16)" : "rgba(255,255,255,.035)");
    glaze.addColorStop(.52, "rgba(255,255,255,0)");
    glaze.addColorStop(1, light ? "rgba(121,190,195,.08)" : "rgba(126,185,196,.025)");
    ctx.fillStyle = glaze;
    ctx.fill(outline);
  } else {
    const body = ctx.createLinearGradient(0, 0, width * .91, height * .44);
    body.addColorStop(0, light ? "rgba(242,255,254,.48)" : "rgba(25,34,42,.42)");
    body.addColorStop(.48, light ? "rgba(203,233,232,.12)" : "rgba(16,23,31,.24)");
    body.addColorStop(1, light ? "rgba(180,222,224,.24)" : "rgba(33,47,56,.3)");
    ctx.fillStyle = body;
    ctx.fill(outline);
  }
  ctx.restore();

  // A travelling reflection follows the bowed side and turns across the toe.
  const wave = pose.reflection;
  const rim = ctx.createLinearGradient(0, 0, 0, height);
  rim.addColorStop(0, light ? "rgba(255,255,255,.9)" : "rgba(232,249,252,.25)");
  rim.addColorStop(Math.max(0, wave - .17), light ? "rgba(94,138,157,.27)" : "rgba(177,211,219,.13)");
  rim.addColorStop(wave, light ? "rgba(255,255,255,.98)" : "rgba(219,250,255,.84)");
  rim.addColorStop(Math.min(1, wave + .17), light ? "rgba(95,151,176,.3)" : "rgba(164,205,214,.12)");
  rim.addColorStop(1, light ? "rgba(255,255,255,.73)" : "rgba(219,242,246,.3)");
  ctx.save();
  ctx.clip(outline);
  ctx.lineWidth = light ? 5.5 : 6.5;
  ctx.strokeStyle = light ? "rgba(81,155,180,.22)" : "rgba(53,125,172,.21)";
  ctx.stroke(outline);
  const fold = new Path2D();
  fold.moveTo(topWidth * .38, height * .07);
  fold.bezierCurveTo(topWidth * .92, height * .39, sideX * .45, height * .73, sideX, height * .87);
  fold.bezierCurveTo(sideX * .36, height * .75, topWidth * .82, height * .45, topWidth * .38, height * .07);
  ctx.globalAlpha = Math.min(.51, pose.neck * .69);
  ctx.fillStyle = rim;
  ctx.fill(fold);
  ctx.restore();
  ctx.lineWidth = 1.2;
  ctx.strokeStyle = rim;
  ctx.stroke(outline);
}

function measureWorkspace(content: HTMLElement, header: HTMLElement, search: HTMLElement, actions: HTMLElement) {
  const bounds = content.getBoundingClientRect();
  const { paddingLeft, paddingRight } = getComputedStyle(content);
  const inset = parseFloat(paddingLeft);
  return {
    content: { left: bounds.left + inset, width: bounds.width - inset - parseFloat(paddingRight) },
    inset,
    header: header.getBoundingClientRect(),
    search: search.getBoundingClientRect(),
    actions: actions.getBoundingClientRect(),
  };
}

export function useSidebarMotion(shellRef: RefObject<HTMLElement | null>, open: boolean, compact: boolean) {
  const previous = useRef({ open, compact });
  const active = useRef<{ readPose: () => Pose; layout: boolean; stop: () => void } | null>(null);
  const glassSnapshot = useRef<GlassSnapshot | null>(null);

  useLayoutEffect(() => {
    const before = previous.current;
    previous.current = { open, compact };
    const shell = shellRef.current;
    if (!shell || before.open === open || before.compact !== compact) {
      if (before.compact !== compact) active.current?.stop();
      return;
    }
    const content = shell.querySelector<HTMLElement>(".workspace > .content");
    const panel = shell.querySelector<HTMLElement>(":scope > .sidebar");
    const header = shell.querySelector<HTMLElement>(".workspace > .topbar");
    const search = header?.querySelector<HTMLElement>(".command-search");
    const actions = header?.querySelector<HTMLElement>(".top-actions");
    const canvas = shell.querySelector<HTMLCanvasElement>(".sidebar-motion-canvas");
    const liveGlass = shell.querySelector<HTMLCanvasElement>(".sidebar-glass-canvas");
    const menu = shell.querySelector<HTMLElement>(".sidebar-content");
    const toggle = shell.querySelector<HTMLButtonElement>(".sidebar-toggle");
    const reducedMotion = matchMedia("(prefers-reduced-motion: reduce)");
    // Keep this small animated overlay away from the shared WebGL queue.
    const ctx = canvas?.getContext("2d");
    if (!content?.animate || !panel || !header || !search || !actions || !canvas || !menu || !toggle || !ctx || reducedMotion.matches) {
      active.current?.stop();
      return;
    }

    const from = active.current?.readPose() ?? (before.open ? OPEN : CLOSED);
    const layout = active.current?.layout ?? before.open;
    active.current?.stop();
    shell.dataset.sidebarMotion = "";
    shell.dispatchEvent(new Event("sidebarmotionstart"));

    // Read the real endpoints before paint, including centered max-width
    // content and its gutters. Keep the dashboard and its glass on one track.
    shell.dataset.sidebarLayout = "closed";
    const closed = measureWorkspace(content, header, search, actions);
    shell.dataset.sidebarLayout = "open";
    const expanded = measureWorkspace(content, header, search, actions);
    if (!layout) shell.dataset.sidebarLayout = "closed";
    const base = layout ? expanded : closed;

    const button = toggle.offsetWidth + 2;
    const width = menu.offsetWidth + 2;
    const height = menu.offsetHeight + 2;
    const style = getComputedStyle(shell);
    const light = document.documentElement.dataset.theme === "light";
    const padding = parseFloat(style.getPropertyValue("--sidebar-motion-padding"));
    const dpr = Math.min(devicePixelRatio || 1, 1.25);
    const liveWidth = liveGlass ? parseFloat(liveGlass.style.width) || liveGlass.clientWidth : 0;
    const liveHeight = liveGlass ? parseFloat(liveGlass.style.height) || liveGlass.clientHeight : 0;
    if (liveGlass && liveGlass.width > 1 && liveGlass.height > 1 && liveWidth >= width * .8 && liveHeight >= height * .8) {
      const copy = document.createElement("canvas");
      copy.width = liveGlass.width;
      copy.height = liveGlass.height;
      copy.getContext("2d")?.drawImage(liveGlass, 0, 0);
      glassSnapshot.current = {
        canvas: copy,
        left: parseFloat(liveGlass.style.left) || 0,
        top: parseFloat(liveGlass.style.top) || 0,
        width: liveWidth,
        height: liveHeight,
        light,
      };
    }
    const paintWidth = Math.ceil(width + padding * 2);
    const paintHeight = Math.ceil(height + padding * 2);
    canvas.style.width = `${paintWidth}px`;
    canvas.style.height = `${paintHeight}px`;
    canvas.width = Math.ceil(paintWidth * dpr);
    canvas.height = Math.ceil(paintHeight * dpr);
    ctx.setTransform(dpr, 0, 0, dpr, padding * dpr, padding * dpr);
    ctx.imageSmoothingEnabled = true;
    ctx.imageSmoothingQuality = "high";

    const samples = Array.from({ length: 25 }, (_, i) => {
      const offset = i / 24;
      const { room, scaleX, scaleY } = poseAt(from, open, height, offset);
      const contentScale = mix(closed.content.width, expanded.content.width, room) / base.content.width;
      const contentShift = mix(closed.content.left, expanded.content.left, room) - base.content.left + base.inset * (1 - contentScale);
      const headerLeft = mix(closed.header.left, expanded.header.left, room);
      const headerScale = mix(closed.header.width, expanded.header.width, room) / base.header.width;
      // Match each control's own layout while its parent stretches.
      const controlTransform = (key: "search" | "actions") => {
        const left = mix(closed[key].left, expanded[key].left, room);
        const width = mix(closed[key].width, expanded[key].width, room);
        const shift = (left - headerLeft) / headerScale - (base[key].left - base.header.left);
        return `translateX(${shift}px) scaleX(${width / (base[key].width * headerScale)})`;
      };
      return {
        offset,
        content: `translateX(${contentShift}px) scaleX(${contentScale})`,
        header: `translateX(${headerLeft - base.header.left}px) scaleX(${headerScale})`,
        search: controlTransform("search"),
        actions: controlTransform("actions"),
        panel: `scale(${scaleX}, ${scaleY})`,
      };
    });
    const timing: KeyframeAnimationOptions = { duration, fill: "both" };
    const animate = (element: HTMLElement, key: "content" | "header" | "search" | "actions" | "panel") =>
      element.animate(samples.map((sample) => ({ offset: sample.offset, transform: sample[key] })), timing);
    const animation = animate(content, "content");
    // The spring continues on the compositor after the glass fold finishes.
    const animations = [animation, animate(header, "header"), animate(panel, "panel")];
    if (!compact) animations.push(animate(search, "search"), animate(actions, "actions"));
    let frame = 0;
    const progress = () => clamp(Number(animation.currentTime ?? 0) / duration);
    const motion = {
      readPose: () => poseAt(from, open, height, progress()),
      layout,
      stop() {
        if (active.current !== motion) return;
        active.current = null;
        cancelAnimationFrame(frame);
        animation.onfinish = null;
        for (const track of animations) track.cancel();
        toggle.style.transform = "";
        delete shell.dataset.sidebarLayout;
        delete shell.dataset.sidebarMotion;
        canvas.width = 1;
        canvas.height = 1;
        window.removeEventListener("resize", motion.stop);
        reducedMotion.removeEventListener("change", motion.stop);
        document.removeEventListener("visibilitychange", motion.stop);
        shell.dispatchEvent(new Event("sidebarmotionend"));
      },
    };
    active.current = motion;
    animation.onfinish = motion.stop;
    window.addEventListener("resize", motion.stop);
    reducedMotion.addEventListener("change", motion.stop);
    document.addEventListener("visibilitychange", motion.stop);

    const draw = () => {
      const t = progress();
      if (t >= 1) {
        motion.stop();
        return;
      }
      const pose = poseAt(from, open, height, t);
      ctx.clearRect(-padding, -padding, paintWidth, paintHeight);
      paintFold(ctx, pose, width, height, button, light,
        glassSnapshot.current?.light === light ? glassSnapshot.current : undefined);
      const offset = 6 * clamp(pose.button);
      toggle.style.transform = `translate(${offset}px, ${offset}px)`;
      if (t < foldEnd) frame = requestAnimationFrame(draw);
    };
    draw();
  }, [open, compact, shellRef]);

  useLayoutEffect(() => () => active.current?.stop(), []);
}
