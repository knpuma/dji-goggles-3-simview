// Keep links from the original bilingual site working on GitHub Pages.
const requested = new URLSearchParams(location.search).get("lang");
const links = Array.from(document.querySelectorAll(".languages a"));
const other = links.find(link => link.hreflang === requested && requested !== document.documentElement.lang);
if (other && !location.protocol.startsWith("file")) {
  const target = new URL(other.href);
  target.hash = location.hash;
  location.replace(target.href);
}
for (const link of links) {
  link.addEventListener("click", () => { link.hash = location.hash; });
}

const choices = Array.from(document.querySelectorAll(".view-link"));
const shot = document.querySelector("#shot");
for (const choice of choices) {
  choice.addEventListener("click", event => {
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey || event.button !== 0) return;
    event.preventDefault();
    for (const item of choices) item.removeAttribute("aria-current");
    choice.setAttribute("aria-current", "true");
    shot.src = choice.dataset.preview;
    shot.alt = choice.dataset.alt;
    document.querySelector("#zoom").href = choice.href;
    document.querySelector("#full").href = choice.href;
    document.querySelector("#caption").textContent = choice.dataset.caption;
  });
}
