const select = selector => document.querySelector(selector);
const buttons = [...document.querySelectorAll('nav button')];
const metrics = [
  ['temperature_2m', 'Temperature', '°C'],
  ['wind_speed_10m', 'Wind', 'km/h'],
  ['relative_humidity_2m', 'Humidity', '%']
];
let index = 0;

function render() {
  const {status, data} = Locky.sources.weather;
  const [key, label, unit] = metrics[index];
  const value = data?.current?.[key];
  const available = Number.isFinite(value);
  select('#status').textContent = status === 'ready' ? (available ? '10h forecast' : 'No reading') :
    ({loading:'Loading…', stale:'Last known', error:'Offline'})[status];
  select('#reading').textContent = available ? Math.round(value) : '—';
  select('#unit').textContent = available ? unit : '';
  select('#metric').textContent = label;
  buttons.forEach((button, i) => button.classList.toggle('selected', index === i));

  const hours = data?.hourly?.[key];
  const series = Array.isArray(hours) ? hours.slice(0, 10).filter(Number.isFinite) : [];
  if (series.length < 2) {
    select('svg').style.display = 'none';
    return;
  }
  select('svg').style.display = '';
  const low = Math.min(...series);
  const range = Math.max(1, Math.max(...series) - low);
  const points = series.map((t,i) => [3 + 58*i/(series.length-1), 30 - (t-low)*24/range]);
  const line = 'M' + points.join(' L');
  select('#line').setAttribute('d', line);
  select('#area').setAttribute('d', line + ' V38 H3 Z');
  select('#now').setAttribute('cx', 3);
  select('#now').setAttribute('cy', points[0][1]);
  select('#now').setAttribute('opacity', 1);
}

document.addEventListener('click', event => {
  const button = buttons.indexOf(event.target);
  index = button < 0 ? (index + 1) % metrics.length : button;
  const change = select('#change');
  change.classList.remove('reveal');
  void change.offsetWidth;
  change.classList.add('reveal');
  render();
});
window.addEventListener('locky:update', render);
