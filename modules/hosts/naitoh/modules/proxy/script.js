(() => {
  "use strict";

  const logoButton = document.querySelector(".brand-mark");
  const logoSvg = logoButton?.querySelector("svg");
  const returnButton = document.querySelector(".retro-return");
  const siteIcon = document.querySelector("#site-icon");

  if (!logoButton || !logoSvg) return;

  const modernIcon = "./favicon.png";
  const retroIcon = "./img/tux.png";
  const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  // Angular velocity is built from small impulses, then eased toward the target.
  // Repeated clicks add momentum; the easter egg depends on actual speed, not click count.
  const HOVER_SPEED = 180;       // degrees/second while the mark is hovered
  const CLICK_IMPULSE = 90;      // degrees/second added by each click
  const FRICTION = 0.55;         // exponential momentum loss per second
  const RESPONSE = 9.5;          // how quickly the visible speed follows its target
  const EASTER_EGG_SPEED = 850;  // degrees/second
  const MAX_MOMENTUM = 1800;

  let rotation = 0;
  let velocity = 0;
  let momentum = 0;
  let pointerInside = false;
  let previousFrame = 0;
  let frameRequest = 0;

  const isActive = () => pointerInside || logoButton.matches(":focus-visible");

  function setRetro(enabled) {
    document.body.classList.toggle("retro", enabled);
    document.title = enabled ? "~/homelab (old)" : "~/homelab";

    if (siteIcon) siteIcon.href = enabled ? retroIcon : modernIcon;

    momentum = 0;
    velocity = 0;
    previousFrame = 0;

    if (frameRequest) cancelAnimationFrame(frameRequest);
    frameRequest = 0;

    if (location.protocol !== "file:") {
      const url = new URL(location.href);
      if (enabled) url.searchParams.set("retro", "");
      else url.searchParams.delete("retro");
      history.replaceState(null, "", `${url.pathname}${url.search}${url.hash}`);
    }
  }

  function requestSpin() {
    if (reducedMotion || document.body.classList.contains("retro") || frameRequest) return;
    previousFrame = 0;
    frameRequest = requestAnimationFrame(animateSpin);
  }

  function animateSpin(timestamp) {
    frameRequest = 0;
    if (document.body.classList.contains("retro")) return;

    if (!previousFrame) previousFrame = timestamp;
    const delta = Math.min((timestamp - previousFrame) / 1000, 0.04);
    previousFrame = timestamp;

    // Treat clicks as hand-applied impulses. Friction bleeds momentum away,
    // while RESPONSE eases the rendered angular velocity instead of snapping.
    momentum *= Math.exp(-FRICTION * delta);
    const targetVelocity = momentum + (isActive() ? HOVER_SPEED : 0);
    const easing = 1 - Math.exp(-RESPONSE * delta);
    velocity += (targetVelocity - velocity) * easing;

    rotation = (rotation + velocity * delta) % 360;
    logoSvg.style.transform = `rotate(${rotation}deg)`;

    if (velocity >= EASTER_EGG_SPEED) {
      setRetro(true);
      return;
    }

    if (isActive() || momentum > 0.5 || velocity > 0.5) {
      frameRequest = requestAnimationFrame(animateSpin);
    } else {
      velocity = 0;
      previousFrame = 0;
    }
  }

  logoButton.addEventListener("pointerenter", () => {
    pointerInside = true;
    requestSpin();
  });

  logoButton.addEventListener("pointerleave", () => {
    pointerInside = false;
    requestSpin();
  });

  logoButton.addEventListener("focus", requestSpin);
  logoButton.addEventListener("blur", requestSpin);

  logoButton.addEventListener("click", () => {
    if (reducedMotion || document.body.classList.contains("retro")) return;
    momentum = Math.min(momentum + CLICK_IMPULSE, MAX_MOMENTUM);
    requestSpin();
  });

  returnButton?.addEventListener("click", () => setRetro(false));

  document.addEventListener("keydown", (event) => {
    if (event.altKey && event.shiftKey && event.code === "KeyR") {
      event.preventDefault();
      setRetro(!document.body.classList.contains("retro"));
    }
  });

  if (new URLSearchParams(location.search).has("retro")) {
    setRetro(true);
  }
})();
