const $ = (s) => document.querySelector(s);
const inks = ['#f84c73', '#45c5df', '#ff712e', '#a674ff', '#aada68'];
let rank = 0;
[6, 14, 18, 11, 15, 9, 5].forEach((h, i) => {
  const bar = document.createElement('div');
  bar.style.height = h + 'px';
  bar.style.animationDelay = -0.43 * i + 's';
  $('.bars').append(bar);
});
function songs() {
  const rows = Locky.sources.music.data?.feed?.results;
  return Array.isArray(rows)
    ? rows.slice(0, 10).filter((r) => typeof r?.name === 'string' && typeof r.artistName === 'string')
    : [];
}
function draw() {
  const { status } = Locky.sources.music;
  const list = songs();
  rank = rank % (list.length || 1);
  const song = list[rank];
  $('main').style.setProperty('--accent', inks[rank % inks.length]);
  $('b').textContent = song ? '#' + (rank + 1) : '—';
  $('span').textContent = status === 'stale' ? 'SAVED · US' : 'US TOP 10';
  $('strong').textContent = song?.name ?? (status === 'loading' ? 'Loading…' : 'Chart offline');
  $('small').textContent = song?.artistName ?? 'Apple Music';
  $('strong').style.fontSize = !Locky.stacked && song?.name.length > 26 ? '10.5px' : '';
}
addEventListener('locky:update', draw);
document.addEventListener('click', (e) => {
  const count = songs().length;
  if (!count) return;
  const back = e.target.closest('button') === $('button') || e.clientX < 77;
  rank = (rank + count + (back ? -1 : 1)) % count;
  draw();
  if (!Locky.motion) return;
  const timing = { duration: 240, easing: 'ease-out' };
  $('.deck svg').animate(
    [
      { transform: 'rotate(-10deg)', transformOrigin: '90% 10%' },
      { transform: 'none', transformOrigin: '90% 10%' },
    ],
    timing,
  );
  $('strong').animate([{ transform: 'translateY(4px)' }, { transform: 'none' }], timing);
});
