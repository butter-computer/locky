const $ = (s) => document.querySelector(s);
const coasts = ['Honolulu', 'Cascais', 'Sydney'];
let coast = 0,
  feet = false;
// Each flowing strip repeats every 80px. Its period follows the local wave interval.
const layers = ['#54cedb', '#21a5c9', '#1372bd', '#1451ac', '#0b3683'].map((color, i) => {
  const strip = document.createElementNS('http://www.w3.org/2000/svg', 'path');
  strip.setAttribute('fill', color);
  strip.setAttribute('d', 'M0 ' + (48 + i * 6) + ' ' + 'q20 -6 40 0t40 0 '.repeat(4) + 'V90H0Z');
  strip.setAttribute('stroke', i === 2 ? '#e5fcff' : '#ffffff4f');
  strip.setAttribute('stroke-width', i === 2 ? 1.4 : 0.5);
  const wave = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
  wave.setAttribute('viewBox', '0 0 320 82');
  wave.setAttribute('class', 'wave');
  wave.append(strip);
  wave.style.animation = 'flow 6s linear infinite ' + -i * 1.6 + 's ' + (i % 2 ? 'reverse' : 'normal');
  $(i < 2 ? '#back' : '#front').append(wave);
  return wave;
});
function draw() {
  const { status, data } = Witty.sources.sea;
  const reading = data?.[coast]?.current;
  const height = reading?.wave_height;
  const period = reading?.wave_period;
  const angle = reading?.wave_direction;
  const valid = Number.isFinite(height);
  $('main').dataset.coast = coast;
  $('header').textContent = coasts[coast] + (status === 'stale' ? ' · saved' : '');
  $('strong').textContent = valid ? (height * (feet ? 3.28084 : 1)).toFixed(1) : '—';
  $('b').textContent = feet ? 'ft' : 'm';
  $('aside span').textContent = 'Wave height';
  $('aside span:last-child').textContent = Number.isFinite(angle) ? 'From ' + Math.round(angle) + '°' : '';
  $('footer span').textContent = valid ? 'Waves' : status === 'loading' ? 'Loading…' : 'Offline';
  $('footer span:last-child').textContent = Number.isFinite(period) ? period.toFixed(1) + ' s period' : '';
  const seconds = Number.isFinite(period) ? Math.max(4, Math.min(14, period)) : 7;
  layers.forEach((strip, i) => {
    strip.style.animationDuration = seconds * (1 - i * 0.1) + 's';
  });
  $('#boat').style.animationDuration = seconds * 0.7 + 's';
}
addEventListener('witty:update', draw);
document.addEventListener('click', (event) => {
  if (Witty.motion && event.clientY >= (Witty.stacked ? 127 : 58)) {
    for (const part of document.querySelectorAll('#dolphin,#spray')) {
      for (const animation of part.getAnimations()) animation.currentTime = 0;
    }
    return;
  }
  if (event.clientX > 110) feet = !feet;
  else coast = (coast + 1) % coasts.length;
  draw();
  if (Witty.motion)
    $('section').animate([{ transform: 'translateX(-5px)' }, { transform: 'none' }], {
      duration: 195,
      easing: 'ease-out',
    });
});
