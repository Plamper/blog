/// Interactive media gallery wheel (lightbox carousel) for blog posts.
#let post-gallery-script = ```js
(() => {
  const postBody = document.getElementById("post-body");
  if (!postBody) return;

  const expandIcon =
    '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><polyline points="15 3 21 3 21 9"/><polyline points="9 21 3 21 3 15"/><line x1="21" y1="3" x2="14" y2="10"/><line x1="3" y1="21" x2="10" y2="14"/></svg>';
  const playBadgeIcon =
    '<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><polygon points="7 4 20 12 7 20 7 4"/></svg>';

  const items = [];
  postBody.querySelectorAll("img, figure.video-box video").forEach((el) => {
    if (el.tagName === "VIDEO") {
      const figure = el.closest("figure.video-box");
      if (figure && figure.dataset.gallery === "false") return;

      const sources = Array.from(el.querySelectorAll("source"))
        .map((s) => ({
          src: s.getAttribute("src") || "",
          type: s.getAttribute("type") || "",
        }))
        .filter((s) => s.src);
      const directSrc = el.getAttribute("src") || "";
      const primarySrc = (sources[0] && sources[0].src) || directSrc || el.currentSrc || "";
      if (!primarySrc) return;

      const frame = el.closest(".video-frame") || figure;
      const captionEl = figure ? figure.querySelector("figcaption") : null;
      const trigger = document.createElement("button");
      trigger.type = "button";
      trigger.className = "video-gallery-btn";
      trigger.setAttribute("aria-label", "View in gallery");
      trigger.title = "View in gallery";
      trigger.setAttribute("aria-haspopup", "dialog");
      trigger.innerHTML = expandIcon;
      if (frame) {
        frame.appendChild(trigger);
      }

      items.push({
        kind: "video",
        videoEl: el,
        trigger,
        src: primarySrc,
        sources,
        poster: el.getAttribute("poster") || "",
        alt: el.getAttribute("aria-label") || (captionEl ? captionEl.textContent.trim() : ""),
        captionEl,
      });
      return;
    }

    const link = el.closest("a");
    if (link && !link.classList.contains("image-link")) return;
    const figure = el.closest("figure.image-box");
    if (figure && !link) return;

    const trigger = link || el;
    const captionEl = figure ? figure.querySelector("figcaption") : null;
    items.push({
      kind: "image",
      trigger,
      src: (link && link.getAttribute("href")) || el.currentSrc || el.src,
      thumbSrc: el.getAttribute("src") || el.src,
      thumbSrcset: el.getAttribute("srcset") || "",
      alt: el.getAttribute("alt") || "",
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
  let mainVideo = null;
  let captionBox = null;
  let counterEl = null;
  let rawLink = null;
  let closeBtn = null;
  let thumbButtons = [];
  let currentIndex = 0;
  let videoLoadToken = 0;
  let wheelLockUntil = 0;
  let touchStartX = null;
  let touchStartY = null;
  const preloaded = new Set();

  function pauseInlineVideos() {
    items.forEach((item) => {
      if (item.kind === "video" && item.videoEl && !item.videoEl.paused) {
        item.videoEl.pause();
      }
    });
  }

  function resetGalleryVideo() {
    videoLoadToken++;
    if (!mainVideo) return;
    if (!mainVideo.paused) {
      mainVideo.pause();
    }
    mainVideo.replaceChildren();
    mainVideo.removeAttribute("src");
    mainVideo.removeAttribute("poster");
    mainVideo.load();
  }

  function preload(idx) {
    if (items.length <= 1) return;
    const item = items[(idx + items.length) % items.length];
    if (!item) return;
    const url = item.kind === "video" ? item.poster : item.src;
    if (!url || preloaded.has(url)) return;
    preloaded.add(url);
    const img = new Image();
    img.src = url;
  }

  function show(index, direction, resumeTime) {
    const target = ((index % items.length) + items.length) % items.length;
    currentIndex = target;
    const item = items[target];

    mainImg.classList.remove("gallery-slide-next", "gallery-slide-prev");
    mainVideo.classList.remove("gallery-slide-next", "gallery-slide-prev");

    let activeMedia;
    if (item.kind === "video") {
      mainImg.hidden = true;
      mainVideo.hidden = false;
      if (!mainVideo.paused) {
        mainVideo.pause();
      }
      mainVideo.replaceChildren();
      mainVideo.removeAttribute("src");
      if (item.poster) {
        mainVideo.poster = item.poster;
      } else {
        mainVideo.removeAttribute("poster");
      }
      if (item.sources.length > 0) {
        item.sources.forEach((srcEntry) => {
          const sourceEl = document.createElement("source");
          sourceEl.src = srcEntry.src;
          if (srcEntry.type) {
            sourceEl.type = srcEntry.type;
          }
          mainVideo.appendChild(sourceEl);
        });
      } else {
        mainVideo.src = item.src;
      }
      mainVideo.load();
      const token = ++videoLoadToken;
      if (typeof resumeTime === "number" && resumeTime > 0) {
        mainVideo.addEventListener(
          "loadedmetadata",
          () => {
            if (
              token === videoLoadToken &&
              Number.isFinite(mainVideo.duration) &&
              resumeTime < mainVideo.duration
            ) {
              mainVideo.currentTime = resumeTime;
            }
          },
          { once: true }
        );
      }
      activeMedia = mainVideo;
      rawLink.setAttribute("aria-label", "Open original video");
      rawLink.title = "Open original video";
    } else {
      resetGalleryVideo();
      mainVideo.hidden = true;
      mainImg.hidden = false;
      mainImg.src = item.src;
      mainImg.alt = item.alt;
      activeMedia = mainImg;
      rawLink.setAttribute("aria-label", "Open original image");
      rawLink.title = "Open original image";
    }

    if (direction && !reducedMotion()) {
      void activeMedia.offsetWidth;
      activeMedia.classList.add(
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
    dialog.setAttribute("aria-label", "Media gallery");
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
    rawLink.setAttribute("aria-label", "Open original media");
    rawLink.title = "Open original media";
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
    prevBtn.setAttribute("aria-label", "Previous item");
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

    mainVideo = document.createElement("video");
    mainVideo.className = "gallery-video";
    mainVideo.controls = true;
    mainVideo.playsInline = true;
    mainVideo.preload = "metadata";
    mainVideo.hidden = true;

    captionBox = document.createElement("figcaption");
    captionBox.className = "gallery-caption";

    media.append(mainImg, mainVideo);
    figure.append(media, captionBox);

    const nextBtn = document.createElement("button");
    nextBtn.type = "button";
    nextBtn.className = "gallery-nav gallery-next";
    nextBtn.setAttribute("aria-label", "Next item");
    nextBtn.title = "Next";
    nextBtn.innerHTML = nextIcon;
    nextBtn.addEventListener("click", () => step(1));

    stage.append(prevBtn, figure, nextBtn);

    const wheel = document.createElement("div");
    wheel.className = "gallery-wheel";
    wheel.setAttribute("role", "tablist");
    wheel.setAttribute("aria-label", "Post media");

    thumbButtons = items.map((item, idx) => {
      const btn = document.createElement("button");
      btn.type = "button";
      btn.className =
        item.kind === "video" ? "gallery-thumb gallery-thumb--video" : "gallery-thumb";
      btn.setAttribute("role", "tab");
      const labelKind = item.kind === "video" ? "Video" : "Image";
      btn.setAttribute("aria-label", `${labelKind} ${idx + 1}${item.alt ? `: ${item.alt}` : ""}`);
      btn.setAttribute("aria-selected", "false");

      if (item.kind === "video") {
        if (item.poster) {
          const thumbImg = document.createElement("img");
          thumbImg.src = item.poster;
          thumbImg.alt = "";
          thumbImg.loading = "lazy";
          thumbImg.decoding = "async";
          btn.appendChild(thumbImg);
        }
        const badge = document.createElement("span");
        badge.className = "gallery-thumb-badge";
        badge.setAttribute("aria-hidden", "true");
        badge.innerHTML = playBadgeIcon;
        btn.appendChild(badge);
      } else {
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
      }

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
      if (e.target === mainVideo && !mainVideo.paused) return;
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
      resetGalleryVideo();
      document.documentElement.classList.remove("gallery-open");
      const target = items[currentIndex] && items[currentIndex].trigger;
      if (target && typeof target.focus === "function") {
        target.focus({ preventScroll: true });
      }
    });
  }

  function open(index) {
    ensureDialog();
    const item = items[index];
    const resumeTime =
      item && item.kind === "video" && item.videoEl ? item.videoEl.currentTime : 0;
    pauseInlineVideos();
    document.documentElement.classList.add("gallery-open");
    if (!dialog.open) {
      dialog.showModal();
    }
    show(index, 0, resumeTime);
    closeBtn.focus({ preventScroll: true });
  }

  items.forEach((item, idx) => {
    if (item.trigger.tagName !== "A" && item.trigger.tagName !== "BUTTON") {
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