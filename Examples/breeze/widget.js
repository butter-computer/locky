const $ = (s) => document.querySelector(s);
const buttons = [...document.querySelectorAll('nav button')];
const metrics = [
  ['temperature_2m', 'Temperature', '°C', 'heat'],
  ['wind_speed_10m', 'Wind', 'km/h', 'wind'],
  ['relative_humidity_2m', 'Humidity', '%', 'rain'],
];
let index = 0,
  hour = null;
const chart = $('.chart');
function render() {
  const { status, data } = Witty.sources.weather;
  const [key, label, unit, art] = metrics[index];
  const hours = data?.hourly?.[key];
  const series = Array.isArray(hours) ? hours.slice(0, 10) : [];
  const valid = series.length >= 2 && series.every(Number.isFinite);
  if (!valid || (hour !== null && hour >= series.length)) hour = null;
  const value = hour === null ? data?.current?.[key] : series[hour];
  const available = Number.isFinite(value);
  const stamp = hour === null ? null : data?.hourly?.time?.[hour];
  const time = typeof stamp === 'string' ? stamp.slice(11, 16) + ' UTC' : 'Forecast';
  $('main').dataset.metric = art;
  const forecast = valid ? series.length + 'h forecast' : 'Current';
  const detail = hour === null ? forecast : time;
  const states = { loading: 'Loading…', stale: 'Last known', error: 'Offline' };
  $('#status').textContent = states[status] ?? (available ? detail : 'No reading');
  $('#reading').textContent = available ? Math.round(value) : '—';
  $('#unit').textContent = available ? unit : '';
  $('#metric').textContent = label;
  buttons.forEach((b, i) => b.classList.toggle('selected', index === i));
  chart.style.display = valid ? '' : 'none';
  if (!valid) return;
  const low = Math.min(...series),
    range = Math.max(1, Math.max(...series) - low);
  const points = series.map((n, i) => [3 + (58 * i) / (series.length - 1), 30 - ((n - low) * 24) / range]);
  const line = 'M' + points.join(' L');
  $('#line').setAttribute('d', line);
  $('#trace').setAttribute('d', line);
  $('#area').setAttribute('d', line + ' V38 H3 Z');
  const [x, y] = points[hour ?? 0];
  $('#guide').setAttribute('d', hour === null ? '' : 'M' + x + ' 0V38');
  const dot = $('#point');
  dot.setAttribute('cx', x);
  dot.setAttribute('cy', y);
  dot.setAttribute('rx', (3 * 64) / chart.clientWidth);
  dot.setAttribute('ry', (3 * 38) / chart.clientHeight);
}
document.addEventListener('click', (e) => {
  const button = buttons.indexOf(e.target);
  const bounds = chart.getBoundingClientRect();
  if (
    bounds.width &&
    e.clientX >= bounds.left - 5 &&
    e.clientX <= bounds.right + 5 &&
    e.clientY >= bounds.top - 2 &&
    e.clientY <= bounds.bottom + 3
  ) {
    const count = Math.min(10, Witty.sources.weather.data.hourly[metrics[index][0]].length);
    const nearest = Math.round(
      Math.min(1, Math.max(0, (((e.clientX - bounds.left) / bounds.width) * 64 - 3) / 58)) * (count - 1),
    );
    hour = hour === nearest ? null : nearest;
  } else {
    index = button < 0 ? (index + 1) % metrics.length : button;
    hour = null;
  }
  render();
  if (Witty.motion)
    $('#change').animate([{ transform: 'translateY(5px)' }, { transform: 'none' }], {
      duration: 210,
      easing: 'ease-out',
    });
});
addEventListener('witty:update', render);
