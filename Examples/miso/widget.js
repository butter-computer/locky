const scene = document.querySelector('#scene');
const c = scene.getContext('2d');
const digits = document.querySelector('#digits').getContext('2d');
const glyphs = [
  [14, 17, 19, 21, 25, 17, 14],
  [4, 12, 4, 4, 4, 4, 14],
  [14, 17, 1, 2, 4, 8, 31],
  [30, 1, 1, 14, 1, 1, 30],
  [2, 6, 10, 18, 31, 2, 2],
  [31, 16, 16, 30, 1, 1, 30],
  [14, 16, 16, 30, 17, 17, 14],
  [31, 1, 2, 4, 8, 8, 8],
  [14, 17, 17, 14, 17, 17, 14],
  [14, 17, 17, 15, 1, 1, 14],
  [0, 1, 1, 0, 1, 1, 0],
];
const colors = { x: '#362036', o: '#ffa24a', s: '#db633b', w: '#fff2d4', p: '#fd8b92', r: '#ff446a' };
const cat = [
  '   xx          xx   ',
  '  xoox        xoox  ',
  '  xopoxxxxxxxxopox  ',
  '  xopposososoppsox  ',
  '  xoooosososoooosx  ',
  ' xoooooosoooooooosx ',
  ' xooooooooooooooosx ',
  'xooooooooooooooooosx',
  'xoooooooowwooooooosx',
  'xooooooowwwwoooooosx',
  'xoppooowwwwwwoooppox',
  ' xoooowwwxxwwwoooox ',
  '  xsoowwwwwwwwossx  ',
  '   xxowwwwwwwwoxx   ',
  '    xooowwwwooox    ',
  '   xooowwwwwwooox   ',
  '   xsoowwwwwwoosx   ',
  '   xsoowwwwwwoosx   ',
  '   xsooxwwwwxoosx   ',
  '   xwwoxwwwwxowwx   ',
  '    xxxxxxxxxxxx    ',
];
const heart = [' rr rr ', 'rrrrrrr', 'rrrrrrr', ' rrrrr ', '  rrr  ', '   r   '];
let lastMinute, lastMode;
let twelve = false,
  petTime = -Infinity,
  hearts = 0,
  timer,
  moving,
  stacked;
function rect(x, y, w, h, color) {
  c.fillStyle = color;
  c.fillRect(x, y, w, h);
}
// Rasterize each pixel sprite once. Moving it no longer needs hundreds of fills.
const sprites = new WeakMap();
function sprite(rows, x, y) {
  let image = sprites.get(rows);
  if (!image) {
    image = document.createElement('canvas');
    image.width = Math.max(...rows.map((row) => row.length));
    image.height = rows.length;
    const ctx = image.getContext('2d');
    rows.forEach((line, j) => {
      for (let i = 0; i < line.length; ++i) {
        const color = colors[line[i]];
        if (!color) continue;
        ctx.fillStyle = color;
        ctx.fillRect(i, j, 1, 1);
      }
    });
    sprites.set(rows, image);
  }
  c.drawImage(image, x, y);
}
function clock(now) {
  let h = now.getHours();
  const suffix = twelve ? (h < 12 ? ' AM' : ' PM') : '';
  if (twelve) h = h % 12 || 12;
  const pair = (n) => String(n).padStart(2, '0');
  const time = pair(h) + ':' + pair(now.getMinutes());
  digits.clearRect(0, 0, 25, 7);
  digits.fillStyle = '#fff4cc';
  [...time].forEach((char, i) => {
    const colon = char === ':';
    glyphs[colon ? 10 : Number(char)].forEach((row, y) => {
      for (let bit = 0; bit < 5; bit++)
        if (row & (1 << bit)) {
          digits.fillRect([0, 6, 12, 14, 20][i] + (colon ? 0 : 4 - bit), y, 1, 1);
        }
    });
  });
  document.querySelector('small').textContent =
    now.toLocaleDateString('en-US', { weekday: 'short', day: 'numeric' }).replace(',', '').toUpperCase() +
    suffix;
}
const head = cat.slice(0, 14);
const body = cat.slice(14);
const plant = ['  oo  ', ' oooo ', ' oooo ', 'o oo o', '  oo  ', '  oo  '];
const cactus = [
  '    s   ',
  '  o s o ',
  '  oosoo ',
  '  oosoo ',
  '   oso  ',
  '   www  ',
  '  wwwww ',
  '  wwwww ',
];
const paw = ['  xxx  ', ' xwwwx ', 'xwpwpwx', 'xwwwwwx', ' xpppx ', ' xwwwx ', '  xxx  '];

// Bend the tail from the base, delaying the tip so it follows the swing.
function tail(t) {
  const points = [];
  for (let i = 0; i <= 13; i++) {
    const u = i / 13;
    const swing = Math.sin(t - u * 1.2);
    points.push([
      Math.round(14 + 10 * Math.sin(u * 1.9) + swing * 4 * u * u),
      Math.round(18 - 11 * u * u + Math.cos(t - 0.8) * 2 * u),
    ]);
  }
  for (const [x, y] of points) rect(x - 2, y - 2, 5, 5, colors.x);
  points.forEach(([x, y], i) =>
    rect(x - 1, y - 1, 3, 3, i > 11 ? colors.w : i % 5 === 3 ? colors.s : colors.o),
  );
}

function drawCat(floor, frame, elapsed, tall) {
  const happy = elapsed >= 0 && elapsed < 1300;
  const animated = Locky.motion;
  const jump = animated && happy ? [0, 3, 4, 2, 0][Math.floor(elapsed / 70)] || 0 : 0;
  const scale = tall ? 1.5 : 1;
  const x = tall ? 33 : 10;
  const y = floor - 21 * scale;
  const phase = frame % 52;
  const wave = animated && !happy && phase >= 8 && phase < 23;
  const breathing = animated && !happy && frame % 24 >= 12 ? -1 : 0;
  const glance = animated && phase >= 30 && phase < 40 ? 1 : 0;

  rect(x, floor, 24 * scale, 1, '#6b354f');
  c.save();
  c.translate(x, y - jump);
  c.scale(scale, scale);
  tail(frame * 0.28);
  sprite(body, 0, 14);
  rect(5, 13, 10, 2, colors.o);
  rect(8, 13, 4, 2, colors.w);
  sprite(head, glance, breathing);
  for (const eye of [5 + glance, 13 + glance]) {
    if (happy) {
      rect(eye - 1, 8, 4, 1, colors.x);
      rect(eye, 7, 2, 1, colors.x);
    } else {
      const blink = phase === 6 || phase === 33;
      rect(eye + glance, 7 + breathing + (blink ? 1 : 0), 2, blink ? 1 : 3, colors.x);
    }
  }
  if (happy || wave) {
    rect(8, 11 + breathing, 4, 2, colors.w);
    rect(8, 11 + breathing, 1, 1, colors.x);
    rect(11, 11 + breathing, 1, 1, colors.x);
    rect(9, 12 + breathing, 2, 1, colors.x);
  }
  if (wave) {
    const lift = Math.min(1, (phase - 7) / 3, (23 - phase) / 3);
    const px = Math.round(2 - lift * 5 + Math.sin((phase - 9) * 0.95) * lift);
    const py = Math.round(13 - lift * 5);
    const arm = Array.from({ length: 8 }, (_, i) => [
      Math.round(px + 3 + ((5 - px - 3) * i) / 7),
      Math.round(py + 4 + ((12 - py) * i) / 7),
    ]);
    for (const [ax, ay] of arm) rect(ax - 2, ay - 2, 5, 5, colors.x);
    for (const [ax, ay] of arm) rect(ax - 1, ay - 1, 3, 3, colors.o);
    sprite(paw, px, py);
  }
  c.restore();
  if (happy) {
    const rise = animated ? Math.floor(elapsed / 260) : 0;
    for (let i = 0; i < hearts; i++) {
      sprite(heart, x + 10 * scale - 3 + (i - (hearts - 1) / 2) * 10, Math.floor(y) - 8 - rise + (i % 2));
    }
  }
}

function paint() {
  const now = new Date();
  const tall = Locky.stacked;
  const h = tall ? 81 : 41;
  // Two pixels per unit keep the larger stacked cat aligned to the pixel grid.
  if (scene.width !== 192) scene.width = 192;
  if (scene.height !== 2 * h) scene.height = 2 * h;
  c.setTransform(2, 0, 0, 2, 0, 0);
  c.imageSmoothingEnabled = false;
  const floor = h - 6;
  const day = now.getHours() >= 7 && now.getHours() < 18;
  const frame = Locky.motion ? Math.floor(performance.now() / 100) : 0;
  const sky = c.createLinearGradient(0, 0, 0, floor);
  sky.addColorStop(0, day ? '#21599d' : '#241947');
  sky.addColorStop(0.6, day ? '#5987cc' : '#694194');
  sky.addColorStop(1, day ? '#f8b69c' : '#da779e');
  rect(0, 0, 96, h, sky);
  for (let i = 1; i < 22; i++) {
    const x = (i * 59) % 94,
      y = ((i * i * 3) % (floor - 8)) + 2;
    rect(x, y, 1, 1, (i + Math.floor(frame / 7)) % 4 ? '#e8dafe80' : '#fffaef');
  }
  if (tall) {
    const streak = frame % 120;
    if (Locky.motion && streak < 12) {
      for (let j = 0; j < 5; j++) {
        rect(
          streak * 7 + j * 2 + 9,
          40 - streak - j,
          2,
          1,
          ['#fff9d6', '#fff3b8', '#ffd3ad', '#ffd3ad88', '#ffd3ad44'][j],
        );
      }
    }
    rect(78, 9, 7, 9, '#ffe7a6');
    rect(77, 10, 9, 7, '#ffe7a6');
    if (!day) {
      rect(77, 8, 5, 7, '#37225a');
      rect(76, 9, 7, 5, '#37225a');
    }
  }
  for (let x = 0; x < 96; x += 7) {
    const roof = floor - 3 - ((x * 3 + 2) % (tall ? 22 : 6));
    rect(x, roof, 7, floor - roof, x % 2 ? '#45376a' : '#352857');
    for (let j = roof + 2; j < floor; j += 4) {
      rect(x + 1, j, 1, 2, (x + j) % 5 ? '#75507c' : '#ffbf88');
      rect(x + 4, j, 1, 2, (x + j) % 7 ? '#56406d' : '#ffcf83');
    }
  }
  rect(0, floor, 96, 6, '#442544');
  rect(0, floor, 96, 1, '#ffaf97');
  rect(0, floor + 1, 96, 2, '#a84e68');
  drawCat(floor, frame, performance.now() - petTime, tall);
  if (tall) {
    sprite(plant, 11, floor - 11);
    rect(12, floor - 5, 4, 5, '#f5a27a');
    sprite(cactus, 78, floor - 8);
  }
  if (lastMinute !== Math.floor(now.getTime() / 60000) || lastMode !== twelve) {
    lastMinute = Math.floor(now.getTime() / 60000);
    lastMode = twelve;
    clock(now);
  }
}
function minuteTick() {
  paint();
  timer = setTimeout(minuteTick, 60000 - (Date.now() % 60000));
}
function update() {
  if (stacked === Locky.stacked && moving === Locky.motion) return;
  stacked = Locky.stacked;
  moving = Locky.motion;
  clearInterval(timer);
  if (moving) {
    paint();
    timer = setInterval(paint, 100);
  } else {
    minuteTick();
  }
}
addEventListener('locky:update', update);
document.addEventListener('click', (event) => {
  if (Locky.stacked ? event.clientY < 64 : event.clientX > 78) twelve = !twelve;
  else {
    hearts = (hearts % 3) + 1;
    petTime = performance.now();
    setTimeout(paint, 1310);
  }
  paint();
});
