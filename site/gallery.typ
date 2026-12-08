/// Interactive image gallery wheel (lightbox carousel) for blog posts.
#let post-gallery-script = ```js
(() => {
  const postBody = document.getElementById("post-body");
  if (!postBody) return;

  const items = [];
  postBody.querySelectorAll("img").forEach((img) => {
    const link = img.closest("a");
    if (link && !link.classList.contains("image-link")) return;
    const figure = img.closest("figure.image-box");
    if (figure && !link) return;

    const trigger = link || img;
    const captionEl = figure ? figure.querySelector("figcaption") : null;
    items.push({
      trigger,
      src: (link && link.getAttribute("href")) || img.currentSrc || img.src,
      thumbSrc: img.getAttribute("src") || img.src,
      thumbSrcset: img.getAttribute("srcset") || "",
      alt: img.getAttribute("alt") || "",
      captionEl,
    });
  });

  if (items.length === 0) return;

  const reducedMotion = () =>
    window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  const prevIcon =
    '<svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><polyline points="15 18 9 12 15 6"/></svg>';
  const nextIcon =
    '<svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><polyline points="9 18 15 12 9 6"/></svg>';
  const closeIcon =
    '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><line x1="18" y1="6" x2="6" y2="18"/><line x1="6" y1="6" x2="18" y2="18"/></svg>';
  const openRawIcon =
    '<svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6"/><polyline points="15 3 21 3 21 9"/><line x1="10" y1="14" x2="21" y2="3"/></svg>';

  let dialog = null;
  let shell = null;
  let stage = null;
  let mainImg = null;
  let captionBox = null;
  let counterEl = null;
  let rawLink = null;
  let closeBtn = null;
  let thumbButtons = [];
  let currentIndex = 0;
  let wheelLockUntil = 0;
  let touchStartX = null;
  let touchStartY = null;
  const preloaded = new Set();

  function preload(idx) {
    if (items.length <= 1) return;
    const item = items[(idx + items.length) % items.length];
    if (!item || preloaded.has(item.src)) return;
    preloaded.add(item.src);
    const img = new Image();
    img.src = item.src;
  }

  function show(index, direction) {
    const target = ((index % items.length) + items.length) % items.length;
    currentIndex = target;
    const item = items[target];

    mainImg.classList.remove("gallery-slide-next", "gallery-slide-prev");
    mainImg.src = item.src;
    mainImg.alt = item.alt;

    if (direction && !reducedMotion()) {
      void mainImg.offsetWidth;
      mainImg.classList.add(
        direction > 0 ? "gallery-slide-next" : "gallery-slide-prev"
      );
    }

    rawLink.href = item.src;
    counterEl.textContent =
      items.length > 1 ? `${target + 1} / ${items.length}` : "";

    captionBox.replaceChildren();
    if (item.captionEl) {
      item.captionEl.childNodes.forEach((node) => {
        captionBox.appendChild(node.cloneNode(true));
      });
      captionBox.hidden = false;
    } else if (item.alt) {
      captionBox.textContent = item.alt;
      captionBox.hidden = false;
    } else {
      captionBox.hidden = true;
    }

    thumbButtons.forEach((btn, idx) => {
      const active = idx === target;
      btn.classList.toggle("is-active", active);
      btn.setAttribute("aria-selected", active ? "true" : "false");
      if (active) {
        btn.scrollIntoView({
          behavior: reducedMotion() ? "auto" : "smooth",
          inline: "center",
          block: "nearest",
        });
      }
    });

    preload(target + 1);
    preload(target - 1);
  }

  function step(delta) {
    if (items.length <= 1) return;
    show(currentIndex + delta, delta);
  }

  function ensureDialog() {
    if (dialog) return;

    dialog = document.createElement("dialog");
    dialog.className = "gallery-dialog";
    dialog.setAttribute("aria-label", "Image gallery");
    dialog.dataset.single = items.length <= 1 ? "true" : "false";

    shell = document.createElement("div");
    shell.className = "gallery-shell";

    const topbar = document.createElement("div");
    topbar.className = "gallery-topbar";

    counterEl = document.createElement("span");
    counterEl.className = "gallery-counter";
    counterEl.setAttribute("aria-live", "polite");

    const actions = document.createElement("div");
    actions.className = "gallery-actions";

    rawLink = document.createElement("a");
    rawLink.className = "gallery-btn gallery-open-raw";
    rawLink.target = "_blank";
    rawLink.rel = "noopener noreferrer";
    rawLink.setAttribute("aria-label", "Open original image");
    rawLink.title = "Open original image";
    rawLink.innerHTML = openRawIcon;

    closeBtn = document.createElement("button");
    closeBtn.type = "button";
    closeBtn.className = "gallery-btn gallery-close";
    closeBtn.setAttribute("aria-label", "Close gallery");
    closeBtn.title = "Close (Esc)";
    closeBtn.innerHTML = closeIcon;
    closeBtn.addEventListener("click", () => dialog.close());

    actions.append(rawLink, closeBtn);
    topbar.append(counterEl, actions);

    stage = document.createElement("div");
    stage.className = "gallery-stage";

    const prevBtn = document.createElement("button");
    prevBtn.type = "button";
    prevBtn.className = "gallery-nav gallery-prev";
    prevBtn.setAttribute("aria-label", "Previous image");
    prevBtn.title = "Previous";
    prevBtn.innerHTML = prevIcon;
    prevBtn.addEventListener("click", () => step(-1));

    const figure = document.createElement("figure");
    figure.className = "gallery-figure";

    const media = document.createElement("div");
    media.className = "gallery-media";

    mainImg = document.createElement("img");
    mainImg.className = "gallery-img";
    mainImg.alt = "";

    captionBox = document.createElement("figcaption");
    captionBox.className = "gallery-caption";

    media.appendChild(mainImg);
    figure.append(media, captionBox);

    const nextBtn = document.createElement("button");
    nextBtn.type = "button";
    nextBtn.className = "gallery-nav gallery-next";
    nextBtn.setAttribute("aria-label", "Next image");
    nextBtn.title = "Next";
    nextBtn.innerHTML = nextIcon;
    nextBtn.addEventListener("click", () => step(1));

    stage.append(prevBtn, figure, nextBtn);

    const wheel = document.createElement("div");
    wheel.className = "gallery-wheel";
    wheel.setAttribute("role", "tablist");
    wheel.setAttribute("aria-label", "Post images");

    thumbButtons = items.map((item, idx) => {
      const btn = document.createElement("button");
      btn.type = "button";
      btn.className = "gallery-thumb";
      btn.setAttribute("role", "tab");
      btn.setAttribute("aria-label", `Image ${idx + 1}${item.alt ? `: ${item.alt}` : ""}`);
      btn.setAttribute("aria-selected", "false");

      const thumbImg = document.createElement("img");
      thumbImg.src = item.thumbSrc;
      if (item.thumbSrcset) {
        thumbImg.srcset = item.thumbSrcset;
        thumbImg.sizes = "72px";
      }
      thumbImg.alt = "";
      thumbImg.loading = "lazy";
      thumbImg.decoding = "async";

      btn.appendChild(thumbImg);
      btn.addEventListener("click", () => {
        if (idx === currentIndex) return;
        show(idx, idx > currentIndex ? 1 : -1);
      });
      wheel.appendChild(btn);
      return btn;
    });

    shell.append(topbar, stage, wheel);
    dialog.appendChild(shell);
    document.body.appendChild(dialog);

    dialog.addEventListener("click", (e) => {
      if (
        e.target === dialog ||
        e.target === shell ||
        e.target === topbar ||
        e.target === stage ||
        e.target === figure ||
        e.target === media
      ) {
        dialog.close();
      }
    });

    dialog.addEventListener("keydown", (e) => {
      if (items.length <= 1) return;
      if (e.key === "ArrowRight" || e.key === "ArrowDown") {
        e.preventDefault();
        step(1);
      } else if (e.key === "ArrowLeft" || e.key === "ArrowUp") {
        e.preventDefault();
        step(-1);
      } else if (e.key === "Home") {
        e.preventDefault();
        show(0, -1);
      } else if (e.key === "End") {
        e.preventDefault();
        show(items.length - 1, 1);
      }
    });

    dialog.addEventListener(
      "wheel",
      (e) => {
        if (items.length <= 1) return;
        e.preventDefault();
        const delta =
          Math.abs(e.deltaX) > Math.abs(e.deltaY) ? e.deltaX : e.deltaY;
        const now = Date.now();
        if (now < wheelLockUntil || Math.abs(delta) < 18) return;
        wheelLockUntil = now + 260;
        step(delta > 0 ? 1 : -1);
      },
      { passive: false }
    );

    stage.addEventListener(
      "touchstart",
      (e) => {
        if (e.touches.length !== 1) {
          touchStartX = null;
          touchStartY = null;
          return;
        }
        touchStartX = e.touches[0].clientX;
        touchStartY = e.touches[0].clientY;
      },
      { passive: true }
    );

    stage.addEventListener(
      "touchend",
      (e) => {
        if (touchStartX === null || e.changedTouches.length !== 1) return;
        const dx = e.changedTouches[0].clientX - touchStartX;
        const dy = e.changedTouches[0].clientY - touchStartY;
        touchStartX = null;
        touchStartY = null;
        if (Math.abs(dx) > 45 && Math.abs(dx) > Math.abs(dy) * 1.2) {
          step(dx < 0 ? 1 : -1);
        }
      },
      { passive: true }
    );

    dialog.addEventListener("close", () => {
      document.documentElement.classList.remove("gallery-open");
      const target = items[currentIndex] && items[currentIndex].trigger;
      if (target && typeof target.focus === "function") {
        target.focus({ preventScroll: true });
      }
    });
  }

  function open(index) {
    ensureDialog();
    document.documentElement.classList.add("gallery-open");
    if (!dialog.open) {
      dialog.showModal();
    }
    show(index, 0);
    closeBtn.focus({ preventScroll: true });
  }

  items.forEach((item, idx) => {
    if (item.trigger.tagName !== "A") {
      item.trigger.classList.add("image-gallery-trigger");
      item.trigger.tabIndex = 0;
      item.trigger.setAttribute("role", "button");
      item.trigger.setAttribute("aria-haspopup", "dialog");
      item.trigger.addEventListener("keydown", (e) => {
        if (e.key === "Enter" || e.key === " ") {
          e.preventDefault();
          open(idx);
        }
      });
    }

    item.trigger.addEventListener("click", (e) => {
      if (e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || e.button !== 0) {
        return;
      }
      e.preventDefault();
      open(idx);
    });
  });
})();
```.text
