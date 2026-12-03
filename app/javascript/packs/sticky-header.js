// toggles .is-sticky on header.top-header once it's top of viewport
// same behavior as library website except this attaches every turbolinks/turbo navigation (fresh DOM node each time)

function initStickyHeader() {
  const header = document.querySelector('header.top-header');
  if (!header || !('IntersectionObserver' in window)) return;

  const observer = new IntersectionObserver(
    (entries) => {
      entries.forEach((entry) => {
        header.classList.toggle('is-sticky', entry.intersectionRatio < 1);
      });
    },
    { threshold: [1] },
  );

  observer.observe(header);
}

document.addEventListener('turbolinks:load', initStickyHeader);
document.addEventListener('turbo:load', initStickyHeader);

if (document.readyState === 'loading') {
  document.addEventListener('DOMContentLoaded', initStickyHeader, { once: true });
} else {
  initStickyHeader();
}

