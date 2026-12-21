const $ = (s) => document.querySelector(s);
let metric = 0,
  map = false;
const fields = [
  ['altitude', 'km', 'Altitude'],
  ['velocity', 'km/h', 'Velocity'],
  ['latitude', '°', 'Latitude'],
  ['longitude', '°', 'Longitude'],
];
$('.sky').style.background = Array.from(
  { length: 55 },
  (_, i) =>
    'radial-gradient(circle at ' +
    ((i * 71) % 101) +
    '% ' +
    ((i * i * 13) % 103) +
    '%,#bfdeff 0 .4px,transparent .8px)',
).join(',');
function draw() {
  const { data, status } = Witty.sources.orbit;
  const [key, unit, label] = fields[metric];
  const value = data?.[key];
  const valid = Number.isFinite(value);
  const recent = Math.abs(Date.now() / 1000 - data?.timestamp) < 120;
  $('span').textContent =
    status === 'loading' ? '···' : !valid ? 'OFFLINE' : status === 'ready' && recent ? 'LIVE' : 'LAST';
  $('strong').textContent = valid
    ? metric < 2
      ? Math.round(value).toLocaleString('en-US')
      : value.toFixed(1)
    : '—';
  $('strong').style.fontSize = metric === 1 ? '18px' : '25px';
  $('b').textContent = unit;
  $('small').textContent = label.toUpperCase();
  const coordinate = (n, a, b) =>
    Number.isFinite(n) ? Math.abs(n).toFixed(2) + '° ' + (n < 0 ? a : b) : '—';
  const located =
    Number.isFinite(data?.latitude) &&
    Number.isFinite(data?.longitude) &&
    Math.abs(data.latitude) <= 90 &&
    Math.abs(data.longitude) <= 180;
  $('.target').hidden = !located;
  if (located) {
    $('.target').style.left = (data.longitude + 180) / 3.6 + '%';
    $('.target').style.top = (90 - data.latitude) / 1.8 + '%';
  }
  $('main').classList.toggle('mapping', map);
  $('em').textContent = coordinate(data?.latitude, 'S', 'N');
  $('em:last-child').textContent = coordinate(data?.longitude, 'W', 'E');
}
addEventListener('witty:update', draw);
setInterval(draw, 30000);
document.addEventListener('click', (e) => {
  const switchView = e.clientX < 88 || e.target.closest('.atlas');
  if (switchView) map = !map;
  else metric = (metric + 1) % fields.length;
  draw();
  if (!Witty.motion) return;
  const timing = { duration: 245, easing: 'ease-out' };
  if (!switchView) $('section').animate([{ transform: 'translateY(4px)' }, { transform: 'none' }], timing);
  else if (!map) $('.iss').animate([{ translate: '-18px 7px' }, { translate: '0 0' }], timing);
});
