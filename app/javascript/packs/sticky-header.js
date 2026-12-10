// toggles .is-sticky on header.top-header once it's top of viewport
// same behavior as library website except this attaches every turbolinks/turbo navigation (fresh DOM node each time)

function updateStickyHeader() {
  const header = document.querySelector('body:not(.dashboard) header.top-header');
  if (!header) return;

  if (window.scrollY <= 0) {
    header.classList.remove('is-sticky');
  } else if (window.scrollY > header.offsetHeight) {
    header.classList.add('is-sticky');
  }
}

// window/document listeners survive turbolinks... the header is looked up each time
window.addEventListener('scroll', updateStickyHeader, { passive: true });
document.addEventListener('turbolinks:load', updateStickyHeader);
document.addEventListener('turbo:load', updateStickyHeader);
updateStickyHeader();
