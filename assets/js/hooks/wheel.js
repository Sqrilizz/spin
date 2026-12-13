const COLORS = [
  "#e4572e",
  "#f0b429",
  "#9cbf74",
  "#0e6b4f",
  "#2f7f9e",
  "#ebd9b4",
  "#c97c5d",
  "#5c6b78",
];

const INK = "#241a10";
const CREAM = "#f7f0e3";
const BACKGROUND = "#12100e";

function hexToRgb(hex) {
  const value = hex.replace("#", "");
  return [
    parseInt(value.slice(0, 2), 16),
    parseInt(value.slice(2, 4), 16),
    parseInt(value.slice(4, 6), 16),
  ];
}

function luminance(hex) {
  const [r, g, b] = hexToRgb(hex).map((channel) => {
    const value = channel / 255;
    return value <= 0.03928 ? value / 12.92 : Math.pow((value + 0.055) / 1.055, 2.4);
  });
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

function contrast(a, b) {
  const high = Math.max(a, b);
  const low = Math.min(a, b);
  return (high + 0.05) / (low + 0.05);
}

const INK_LUMINANCE = luminance(INK);
const CREAM_LUMINANCE = luminance(CREAM);
const LABEL_COLORS = COLORS.map((color) =>
  contrast(luminance(color), INK_LUMINANCE) >= contrast(luminance(color), CREAM_LUMINANCE)
    ? INK
    : CREAM,
);

function modulo(value, base) {
  return ((value % base) + base) % base;
}

function fitText(context, text, maxWidth) {
  if (context.measureText(text).width <= maxWidth) return text;
  const characters = Array.from(text);
  let low = 0;
  let high = characters.length;

  while (low < high) {
    const middle = Math.ceil((low + high) / 2);
    const candidate = `${characters.slice(0, middle).join("").trimEnd()}…`;
    if (context.measureText(candidate).width <= maxWidth) low = middle;
    else high = middle - 1;
  }

  return `${characters.slice(0, Math.max(1, low)).join("").trimEnd()}…`;
}

class WheelRenderer {
  constructor(root, canvas) {
    this.root = root;
    this.canvas = canvas;
    this.context = canvas.getContext("2d");
    this.names = [];
    this.rotation = 0;
    this.frame = 0;
    this.token = 0;
    this.size = 0;

    this.observer = new ResizeObserver(() => this.resize());
    this.observer.observe(root);
    this.resize();
  }

  resize() {
    const size = Math.round(this.root.clientWidth);
    if (!size) return;
    const ratio = Math.min(window.devicePixelRatio || 1, 2);
    this.size = size;
    this.canvas.width = Math.round(size * ratio);
    this.canvas.height = Math.round(size * ratio);
    this.context.setTransform(ratio, 0, 0, ratio, 0, 0);
    this.draw();
  }

  setNames(names) {
    this.names = Array.isArray(names) ? names.slice() : [];
    this.draw();
  }

  setRotation(radians) {
    this.rotation = radians;
    this.canvas.style.transform = `rotate(${radians}rad)`;
  }

  draw() {
    if (!this.size) return;
    const context = this.context;
    const center = this.size / 2;
    const padding = Math.max(8, this.size * 0.014);
    const radius = center - padding;
    const rim = Math.max(4, this.size * 0.009);

    context.clearRect(0, 0, this.size, this.size);
    context.beginPath();
    context.arc(center, center, radius, 0, Math.PI * 2);
    context.fillStyle = "#1b1713";
    context.fill();

    if (this.names.length === 0) {
      this.drawEmpty(context, center, radius, rim);
      return;
    }

    const count = this.names.length;
    const segment = (Math.PI * 2) / count;

    for (let index = 0; index < count; index += 1) {
      const start = -Math.PI / 2 + index * segment;
      context.beginPath();
      context.moveTo(center, center);
      context.arc(center, center, radius, start, start + segment);
      context.closePath();
      context.fillStyle = COLORS[index % COLORS.length];
      context.fill();
      context.lineWidth = Math.max(2, this.size * 0.0042);
      context.strokeStyle = BACKGROUND;
      context.stroke();
    }

    const fontSize = Math.max(9, Math.min(this.size * 0.03, segment * radius * 0.42, 20));
    context.font = `700 ${fontSize}px Manrope, system-ui, sans-serif`;
    context.textBaseline = "middle";

    for (let index = 0; index < count; index += 1) {
      const middle = -Math.PI / 2 + (index + 0.5) * segment;
      const flipped = middle > Math.PI / 2 && middle < Math.PI * 1.5;
      const label = fitText(context, this.names[index], radius * 0.62);

      context.save();
      context.translate(center, center);
      context.rotate(middle + (flipped ? Math.PI : 0));
      context.fillStyle = LABEL_COLORS[index % LABEL_COLORS.length];
      context.textAlign = flipped ? "left" : "right";
      context.fillText(label, (flipped ? -1 : 1) * (radius - rim - 14), 0);
      context.restore();
    }

    context.beginPath();
    context.arc(center, center, radius, 0, Math.PI * 2);
    context.strokeStyle = CREAM;
    context.lineWidth = rim;
    context.stroke();

    context.beginPath();
    context.arc(center, center, radius - rim * 1.6, 0, Math.PI * 2);
    context.strokeStyle = "rgba(18, 16, 14, 0.18)";
    context.lineWidth = Math.max(1, rim * 0.2);
    context.stroke();
  }

  drawEmpty(context, center, radius, rim) {
    context.strokeStyle = "rgba(244, 237, 225, 0.07)";
    context.lineWidth = Math.max(1, this.size * 0.0025);

    for (let index = 0; index < 12; index += 1) {
      const angle = (index / 12) * Math.PI * 2;
      context.beginPath();
      context.moveTo(
        center + Math.cos(angle) * radius * 0.2,
        center + Math.sin(angle) * radius * 0.2,
      );
      context.lineTo(center + Math.cos(angle) * radius, center + Math.sin(angle) * radius);
      context.stroke();
    }

    context.beginPath();
    context.arc(center, center, radius, 0, Math.PI * 2);
    context.strokeStyle = CREAM;
    context.lineWidth = rim;
    context.stroke();

    context.fillStyle = "#a99f92";
    context.font = `600 ${Math.max(13, this.size * 0.027)}px Manrope, system-ui, sans-serif`;
    context.textAlign = "center";
    context.textBaseline = "middle";
    context.fillText("Waiting for players", center, center + radius * 0.58);
  }

  spin({ winnerIndex, jitter, duration }) {
    if (this.names.length === 0) return;

    const segment = (Math.PI * 2) / this.names.length;
    const targetModulo = modulo(
      -(winnerIndex + 0.5) * segment + jitter * segment,
      Math.PI * 2,
    );
    const delta = modulo(targetModulo - modulo(this.rotation, Math.PI * 2), Math.PI * 2);
    const target = this.rotation + Math.PI * 8 + delta;
    this.animateTo(target, duration);
  }

  animateTo(target, duration) {
    cancelAnimationFrame(this.frame);
    const token = (this.token += 1);
    const startRotation = this.rotation;
    const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    const time = Math.max(450, reducedMotion ? Math.min(duration, 900) : duration);
    const startedAt = performance.now();

    const step = (now) => {
      if (token !== this.token) return;
      const progress = Math.min(1, (now - startedAt) / time);
      const eased = 1 - Math.pow(1 - progress, 4);
      this.setRotation(startRotation + (target - startRotation) * eased);

      if (progress < 1) this.frame = requestAnimationFrame(step);
      else this.frame = 0;
    };

    this.frame = requestAnimationFrame(step);
  }

  destroy() {
    cancelAnimationFrame(this.frame);
    this.observer.disconnect();
  }
}

export const Wheel = {
  mounted() {
    this.renderer = new WheelRenderer(this.el, this.el.querySelector("canvas"));
    this.handledSpin = null;
    this.applyState();

    if (document.fonts && document.fonts.ready) {
      document.fonts.ready.then(() => this.renderer.resize());
    }
  },

  updated() {
    this.applyState();
  },

  destroyed() {
    this.renderer.destroy();
  },

  applyState() {
    const names = JSON.parse(this.el.dataset.names || "[]");
    const spin = JSON.parse(this.el.dataset.spin || "null");

    if (spin) {
      if (spin.id === this.handledSpin) return;
      this.handledSpin = spin.id;
      this.renderer.setNames(spin.names);
      const duration = Number(spin.remaining) || Number(spin.duration);
      this.renderer.spin({
        winnerIndex: spin.winner_index,
        jitter: spin.jitter,
        duration,
      });
      return;
    }

    this.handledSpin = null;
    this.renderer.setNames(names);
  },
};
