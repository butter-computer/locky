const $ = (s) => document.querySelector(s);
let metric = 0;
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
  const { data, status } = Locky.sources.orbit;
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
  $('em').textContent = coordinate(data?.latitude, 'S', 'N');
  $('em:last-child').textContent = coordinate(data?.longitude, 'W', 'E');
}
addEventListener('locky:update', draw);
setInterval(draw, 30000);
document.addEventListener('click', () => {
  metric = (metric + 1) % fields.length;
  draw();
  if (Locky.motion)
    $('section').animate([{ transform: 'translateY(4px)' }, { transform: 'none' }], {
      duration: 220,
      easing: 'ease-out',
    });
});
