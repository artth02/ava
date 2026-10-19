// AVA site: the voice ring, the video modal and the screens tabs. No dependencies.
(() => {
  const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  // Voice ring: 64 bars round the mic, each pulsing at its own pace.
  const ring = document.querySelector("[data-ring]");
  if (ring) {
    const n = 64;
    const bars = document.createDocumentFragment();
    for (let i = 0; i < n; i++) {
      const bar = document.createElement("span");
      bar.className = "bar";
      bar.style.setProperty("--a", `${(360 / n) * i}deg`);
      bar.style.height = `${14 + Math.round(30 * Math.abs(Math.sin(i * 0.7) * Math.cos(i * 0.23)))}px`;
      const inner = document.createElement("i");
      inner.style.setProperty("--d", `${(1.1 + (i % 5) * 0.17).toFixed(2)}s`);
      inner.style.setProperty("--delay", `${(-(i * 0.09)).toFixed(2)}s`);
      bar.append(inner);
      bars.append(bar);
    }
    ring.prepend(bars);
  }

  // The looping demo clip doesn't play for reduced motion.
  document.querySelectorAll("video[data-loop]").forEach((v) => {
    if (reducedMotion) {
      v.removeAttribute("autoplay");
      v.pause();
    }
  });

  // Video modal: the YouTube player is created on open and removed on close, so it stops.
  const modal = document.querySelector("[data-modal]");
  if (modal) {
    const player = modal.querySelector("[data-player]");
    const close = modal.querySelector("[data-close]");
    const id = modal.dataset.youtube;
    let opener = null;

    const open = (from) => {
      opener = from;
      const frame = document.createElement("iframe");
      frame.src = `https://www.youtube-nocookie.com/embed/${id}?autoplay=1&rel=0`;
      frame.title = "AVA in action";
      frame.allow = "autoplay; encrypted-media; picture-in-picture; fullscreen";
      frame.allowFullscreen = true;
      player.replaceChildren(frame);
      modal.hidden = false;
      document.body.style.overflow = "hidden";
      close.focus();
    };
    const shut = () => {
      player.replaceChildren();
      modal.hidden = true;
      document.body.style.overflow = "";
      opener?.focus();
    };

    document.querySelectorAll("[data-open-video]").forEach((b) => b.addEventListener("click", () => open(b)));
    close.addEventListener("click", shut);
    modal.addEventListener("click", (e) => { if (e.target === modal) shut(); });
    modal.addEventListener("keydown", (e) => {
      if (e.key === "Escape") shut();
      if (e.key === "Tab") {
        // Keep focus inside the dialog.
        const items = [...modal.querySelectorAll("button, a[href], iframe")];
        const first = items[0], last = items[items.length - 1];
        if (e.shiftKey && document.activeElement === first) { e.preventDefault(); last.focus(); }
        else if (!e.shiftKey && document.activeElement === last) { e.preventDefault(); first.focus(); }
      }
    });
  }

  // Screens: tabs swap the picture and its caption.
  const tabs = [...document.querySelectorAll("[data-screen]")];
  const img = document.querySelector("[data-screen-img]");
  const caption = document.querySelector("[data-screen-caption]");
  const select = (tab) => {
    tabs.forEach((t) => {
      const on = t === tab;
      t.setAttribute("aria-selected", String(on));
      t.tabIndex = on ? 0 : -1;
    });
    img.src = tab.dataset.src;
    img.alt = tab.dataset.alt;
    caption.textContent = tab.dataset.caption;
  };
  tabs.forEach((t, i) => {
    t.addEventListener("click", () => select(t));
    t.addEventListener("keydown", (e) => {
      const step = e.key === "ArrowRight" ? 1 : e.key === "ArrowLeft" ? -1 : 0;
      if (!step) return;
      const next = tabs[(i + step + tabs.length) % tabs.length];
      select(next);
      next.focus();
    });
  });
})();
