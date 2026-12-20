const $ = (s) => document.querySelector(s);
const cities = ['Tokyo', 'San Francisco', 'Mumbai'];
let city = 0;
for (let x = 0; x < 198; x += 3) {
  const h = 4 + 11 * Math.pow(x / 201, 3) + Math.sin(x * 7) * 3;
  const tree = document.createElementNS('http://www.w3.org/2000/svg', 'path');
  tree.setAttribute('d', 'M' + (x - 6) + ' 82l6 -' + (h + 3) + ' 6 ' + (h + 3) + 'Z');
  $('#trees').append(tree);
}
function draw() {
  const { data, status } = Locky.sources.sun;
  const place = data?.[city];
  const day = place?.daily;
  const now = Date.now() / 1000;
  $('header').textContent = cities[city];
  const index = now >= day?.time?.[1] ? 1 : 0;
  const rise = day?.sunrise?.[index],
    set = day?.sunset?.[index];
  const light = now >= rise && now < set;
  const next = light ? set : day?.sunrise?.[index + (now >= set ? 1 : 0)];
  const valid =
    Number.isFinite(place?.utc_offset_seconds) &&
    Math.abs(place.utc_offset_seconds) < 86400 &&
    [next, rise, set].every((t) => Number.isFinite(t) && Math.abs(t - now) < 172800) &&
    next > now &&
    set > rise;
  $('main').classList.toggle('night', valid && !light);
  const time = (value) => new Date((value + place.utc_offset_seconds) * 1000).toISOString().slice(11, 16);
  $('strong').textContent = valid ? time(next) : '—';
  const minutes = Math.ceil((next - now) / 60);
  $('small').textContent = valid
    ? (light ? 'Sunset' : 'Sunrise') +
      (status === 'stale' ? ' · saved' : ' in ' + Math.floor(minutes / 60) + 'h ' + (minutes % 60) + 'm')
    : status === 'loading'
      ? 'Finding the sun…'
      : 'Unavailable';
  $('footer span').textContent = valid ? '↑ ' + time(rise) : '';
  $('footer span:nth-child(2)').textContent = valid ? 'LOCAL' : '';
  $('footer span:last-child').textContent = valid ? '↓ ' + time(set) : '';
}
addEventListener('locky:update', draw);
setInterval(draw, 30000);
document.addEventListener('click', () => {
  city = (city + 1) % cities.length;
  draw();
  if (Locky.motion)
    $('.disc').animate([{ transform: 'translateY(16px)' }, { transform: 'none' }], {
      duration: 260,
      easing: 'ease-out',
    });
});
