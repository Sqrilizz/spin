export const Fullscreen = {
  mounted() {
    this.handleClick = () => this.toggle();
    this.handleKey = (event) => {
      if (event.metaKey || event.ctrlKey || event.altKey) return;
      if (event.key.toLowerCase() === "f") this.toggle();
    };
    this.el.addEventListener("click", this.handleClick);
    window.addEventListener("keydown", this.handleKey);
  },

  destroyed() {
    this.el.removeEventListener("click", this.handleClick);
    window.removeEventListener("keydown", this.handleKey);
  },

  toggle() {
    if (document.fullscreenElement) {
      document.exitFullscreen().catch(() => {});
    } else {
      document.documentElement.requestFullscreen().catch(() => {});
    }
  },
};
