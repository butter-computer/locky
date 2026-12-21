const $ = (s) => document.querySelector(s);
const inks = ['#f84c73', '#45c5df', '#ff712e', '#a674ff', '#aada68'];
const sleeves = ['#ff78a6', '#61d5ec', '#ff8757', '#bf99fa', '#93de80'];
let rank = 0,
  auto = false,
  timer = null;
[6, 14, 18, 11, 15, 9, 5].forEach((h, i) => {
  const bar = document.createElement('div');
  bar.style.height = h + 'px';
  bar.style.animationDelay = -0.43 * i + 's';
  for (const bars of document.querySelectorAll('.bars')) bars.append(bar.cloneNode());
});
function songs() {
  const rows = Witty.sources.music.data?.feed?.results;
  return Array.isArray(rows)
    ? rows.slice(0, 10).filter((r) => typeof r?.name === 'string' && typeof r.artistName === 'string')
    : [];
}
function draw() {
  const { status } = Witty.sources.music;
  const list = songs();
  rank = rank % (list.length || 1);
  const song = list[rank];
  if (!Witty.interactive || list.length < 2) stop();
  if (!Witty.motion && timer !== null) {
    clearInterval(timer);
    timer = null;
  } else if (auto && Witty.motion && timer === null) {
    timer = setInterval(() => change(1), 5000);
  }
  $('main').style.setProperty('--sleeve', sleeves[rank % sleeves.length]);
  $('main').style.setProperty('--accent', inks[rank % inks.length]);
  $('b').textContent = song ? '#' + (rank + 1) : '—';
  const saved = status === 'stale';
  const chart = saved ? 'SAVED · US' : 'US TOP 10';
  $('span').textContent = timer === null ? chart : saved ? 'AUTO · SAVED' : 'AUTO · US';
  $('strong').textContent = song?.name ?? (status === 'loading' ? 'Loading…' : 'Chart offline');
  $('small').textContent = song?.artistName ?? 'Apple Music';
  $('strong').style.fontSize = !Witty.stacked && song?.name.length > 26 ? '10.5px' : '';
}
addEventListener('witty:update', draw);
function stop() {
  auto = false;
  clearInterval(timer);
  timer = null;
}
function change(step) {
  const count = songs().length;
  if (!count) return;
  rank = (rank + count + step) % count;
  draw();
  if (!Witty.motion) return;
  $('.deck svg').animate(
    [
      { transform: 'rotate(0)' },
      { transform: 'rotate(-24deg)', offset: 0.32 },
      { transform: 'rotate(3deg)', offset: 0.82 },
      { transform: 'rotate(0)' },
    ],
    { duration: 520, easing: 'ease-in-out' },
  );
  $('strong').animate([{ transform: 'translateY(' + step * 5 + 'px)' }, { transform: 'none' }], {
    duration: 235,
    easing: 'ease-out',
  });
  document.querySelectorAll('.notes i').forEach((note, i) => {
    note.animate(
      [
        { transform: 'none', opacity: 0 },
        { opacity: 1, offset: 0.2 },
        { transform: 'translate(' + (i - 1) * 18 + 'px,-32px) rotate(' + (i - 1) * 35 + 'deg)', opacity: 0 },
      ],
      { duration: 740, delay: i * 75, easing: 'ease-out' },
    );
  });
}
document.addEventListener('click', (e) => {
  if (e.target.closest('header,.bars') && Witty.motion && songs().length > 1) {
    if (timer === null) auto = true;
    else stop();
    draw();
    $('b').animate([{ transform: 'scale(1)' }, { transform: 'scale(1.18)' }, { transform: 'scale(1)' }], {
      duration: 265,
    });
    return;
  }
  stop();
  const back = e.target.closest('.deck') || e.target.closest('button') === $('button');
  change(back ? -1 : 1);
});
