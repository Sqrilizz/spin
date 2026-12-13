export const Copy = {
  mounted() {
    this.handleClick = () => this.copy();
    this.el.addEventListener("click", this.handleClick);
  },

  destroyed() {
    this.el.removeEventListener("click", this.handleClick);
  },

  async copy() {
    const value = this.el.dataset.copy;
    if (!value) return;

    try {
      await navigator.clipboard.writeText(value);
      this.flash("Copied");
    } catch {
      const field = document.createElement("textarea");
      field.value = value;
      field.style.position = "fixed";
      field.style.opacity = "0";
      document.body.append(field);
      field.select();

      try {
        document.execCommand("copy");
        this.flash("Copied");
      } catch {
        this.flash(value);
      }

      field.remove();
    }
  },

  flash(text) {
    if (!this.originalLabel) this.originalLabel = this.el.textContent;
    this.el.textContent = text;
    clearTimeout(this.resetTimer);
    this.resetTimer = setTimeout(() => {
      this.el.textContent = this.originalLabel;
    }, 1600);
  },
};
