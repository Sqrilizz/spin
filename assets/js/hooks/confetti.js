const COLORS = ["#e4572e", "#f0b429", "#9cbf74", "#2f7f9e", "#ebd9b4", "#c97c5d", "#f4ede1"];

export const Confetti = {
  mounted() {
    this.frame = 0;
    this.run();
  },

  destroyed() {
    cancelAnimationFrame(this.frame);
  },

  run() {
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;

    const canvas = this.el;
    const context = canvas.getContext("2d");
    const ratio = Math.min(window.devicePixelRatio || 1, 2);
    const width = window.innerWidth;
    const height = window.innerHeight;
    canvas.width = Math.round(width * ratio);
    canvas.height = Math.round(height * ratio);
    context.setTransform(ratio, 0, 0, ratio, 0, 0);

    const origins = [
      { x: width * 0.12, y: height * 0.94, angle: -Math.PI / 3 },
      { x: width * 0.88, y: height * 0.94, angle: (-Math.PI * 2) / 3 },
      { x: width * 0.5, y: height * 0.98, angle: -Math.PI / 2 },
    ];
    const particles = [];

    for (const origin of origins) {
      for (let index = 0; index < 55; index += 1) {
        const speed = 8 + Math.random() * 12;
        const angle = origin.angle + (Math.random() - 0.5) * 0.9;
        particles.push({
          x: origin.x,
          y: origin.y,
          vx: Math.cos(angle) * speed,
          vy: Math.sin(angle) * speed,
          size: 4 + Math.random() * 6,
          color: COLORS[index % COLORS.length],
          rotation: Math.random() * Math.PI,
          spin: (Math.random() - 0.5) * 0.28,
          life: 0,
          ttl: 110 + Math.random() * 80,
        });
      }
    }

    let previous = performance.now();

    const tick = (now) => {
      const delta = Math.min(2.5, (now - previous) / 16.667) || 1;
      previous = now;
      context.clearRect(0, 0, width, height);
      let alive = false;

      for (const particle of particles) {
        particle.life += delta * 1.6;
        if (particle.life >= particle.ttl) continue;

        particle.vy += 0.3 * delta;
        particle.vx *= 0.996;
        particle.vy *= 0.996;
        particle.x += particle.vx * delta;
        particle.y += particle.vy * delta;
        particle.rotation += particle.spin * delta;

        const fadeStart = particle.ttl * 0.72;
        const alpha =
          particle.life < fadeStart
            ? 1
            : Math.max(0, 1 - (particle.life - fadeStart) / (particle.ttl - fadeStart));

        context.save();
        context.translate(particle.x, particle.y);
        context.rotate(particle.rotation);
        context.globalAlpha = alpha;
        context.fillStyle = particle.color;
        context.fillRect(-particle.size / 2, -particle.size / 4, particle.size, particle.size / 2);
        context.restore();
        alive = true;
      }

      if (alive) {
        this.frame = requestAnimationFrame(tick);
      } else {
        context.clearRect(0, 0, width, height);
        this.frame = 0;
      }
    };

    this.frame = requestAnimationFrame(tick);
  },
};
