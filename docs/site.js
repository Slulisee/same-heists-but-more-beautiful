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
