const items = Array.from(document.querySelectorAll('[data-en]'), node => [node,node.textContent]);
const toggle = document.querySelector('#lang');
function language(code) {
  const english = code === 'en';
  document.documentElement.lang = english ? 'en' : 'es';
  for (const [node,original] of items) node.textContent = english ? node.dataset.en : original;
  toggle.textContent = english ? 'Español' : 'English';
  toggle.setAttribute('aria-label',english ? 'Cambiar a español' : 'Switch to English');
  const src = 'assets/signal-' + (english ? 'en' : 'es') + '.png';
  document.querySelector('#shot').src = document.querySelector('#zoom').href = src;
  document.querySelector('#shot').alt = english ? 'SimView telemetry during a local codec test on the Mac' : 'Panel de SimView durante la validación del códec en el Mac';
}
let saved;
try { saved=localStorage.getItem('language'); } catch {}
language(saved || (navigator.language.startsWith('es') ? 'es' : 'en'));
toggle.addEventListener('click',() => {
  const next = document.documentElement.lang === 'es' ? 'en' : 'es';
  language(next); try { localStorage.setItem('language',next); } catch {}
});
