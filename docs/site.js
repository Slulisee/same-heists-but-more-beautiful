'use strict';
const $ = selector => document.querySelector(selector);
const all = selector => [...document.querySelectorAll(selector)];
const crewLink = $('link[rel="canonical"]').href;
const share = $('#share');
let timer;
share.hidden = false;
share.addEventListener('click', async () => {
  clearTimeout(timer);
  try {
    await navigator.clipboard.writeText(crewLink);
    $('#share span').textContent = 'Link copied';
    $('#notice').textContent = 'Installation page copied to clipboard.';
    timer = setTimeout(() => {
      $('#share span').textContent = 'Copy crew link';
      $('#notice').textContent = '';
    }, 3500);
  } catch {
    $('#notice').textContent = 'Share this link: ' + crewLink;
  }
});
function selectCrew(size) {
  all('[data-size]').forEach(button => button.setAttribute('aria-pressed', String(Number(button.dataset.size) === size)));
  $('#big').hidden = size < 5;
  $('#standard').hidden = size >= 5;
}
all('[data-size]').forEach(button => button.addEventListener('click', () => selectCrew(Number(button.dataset.size))));
$('.picker').hidden = false;
selectCrew(6);
const mods = all('.mods li');
function filterMods() {
  const keyword = $('#search').value.toLowerCase().trim();
  const group = $('#group').value;
  let count = 0;
  for (const mod of mods) {
    mod.hidden = (group && mod.dataset.group !== group) || !mod.textContent.toLowerCase().includes(keyword);
    if (!mod.hidden) count++;
  }
  $('#count').textContent = count + ' of ' + mods.length;
}
$('.filters').hidden = false;
$('#search').addEventListener('input', filterMods);
$('#group').addEventListener('change', filterMods);
filterMods();
function openSection() {
  const target = document.getElementById(location.hash.slice(1));
  if (target && target.tagName === 'DETAILS') {
    target.open = true;
    target.scrollIntoView();
  }
}
$('nav a[href="#mods"]').addEventListener('click', () => { $('#catalog').open = true; });
$('a[href="#verify"]').addEventListener('click', () => { $('#verify').open = true; });
window.addEventListener('hashchange', openSection);
openSection();

// For GIFs drawImage uses the default frame, so the still needs no second download.
function setupVault() {
  const art = $('.art');
  const gif = $('.footage img');
  const still = $('.footage canvas');
  const button = $('#motion');
  const preference = window.matchMedia('(prefers-reduced-motion: reduce)');
  function setPaused(paused) {
    gif.hidden = paused;
    still.hidden = !paused;
    button.setAttribute('aria-label', (paused ? 'Play' : 'Pause') + ' vault animation');
    button.querySelector('svg:first-child').toggleAttribute('hidden', paused);
    button.querySelector('svg:last-child').toggleAttribute('hidden', !paused);
  }
  function ready() {
    if (!gif.naturalWidth) return;
    still.getContext('2d').drawImage(gif, 0, 0);
    setPaused(preference.matches);
    art.classList.add('ready');
    button.hidden = false;
    button.addEventListener('click', () => setPaused(!gif.hidden));
    preference.addEventListener('change', () => setPaused(preference.matches));
  }
  if (gif.complete) ready();
  else gif.addEventListener('load', ready, {once:true});
}
setupVault();
