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
  '  xsoowwxwwxwwossx  ',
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
  until = 0,
  hearts = 0,
  timer;
function rect(x, y, w, h, color) {
  c.fillStyle = color;
  c.fillRect(x, y, w, h);
}
function sprite(rows, x, y) {
  rows.forEach((line, j) =>
    [...line].forEach((key, i) => {
      if (colors[key]) rect(x + i, y + j, 1, 1, colors[key]);
    }),
  );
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
function paint() {
  const now = new Date();
  const tall = Locky.stacked;
  const h = tall ? 81 : 41;
  if (scene.height !== h) scene.height = h;
  const floor = h - 6;
  const day = now.getHours() >= 7 && now.getHours() < 18;
  const frame = Locky.motion ? Math.floor(now.getTime() / 160) : 0;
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
    const streak = frame % 80;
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
  const happy = now.getTime() < until;
  const hop = happy && Locky.motion && until - now.getTime() > 1030 ? 2 : 0;
  const x = tall ? 38 : 10,
    y = floor - 21 - hop;
  rect(x - 2, floor, 28, 2, '#6b354f');
  rect(x + 14, y + 18, 13, 3, colors.x);
  rect(x + 15, y + 18, 11, 2, colors.o);
  const flick = Math.round(Math.sin(frame * 0.5) * 2);
  rect(x + 24, y + 12 + flick, 4, 8 - flick, colors.x);
  rect(x + 25, y + 12 + flick, 2, 7 - flick, colors.o);
  rect(x + 25, y + 11 + flick, 2, 2, colors.w);
  sprite(cat, x, y);
  for (const eye of [x + 5, x + 13]) {
    if (happy) {
      rect(eye - 1, y + 8, 4, 1, colors.x);
      rect(eye, y + 7, 2, 1, colors.x);
    } else rect(eye, y + 7, 2, frame % 27 === 7 ? 1 : 3, colors.x);
  }
  if (happy) {
    rect(x + 8, y + 11, 4, 2, colors.w);
    rect(x + 8, y + 11, 1, 1, colors.x);
    rect(x + 11, y + 11, 1, 1, colors.x);
    rect(x + 9, y + 12, 2, 1, colors.x);
    const rise = Locky.motion ? Math.floor((1300 - until + now.getTime()) / 270) : 0;
    for (let i = 0; i < hearts; i++) sprite(heart, x + 6 + (i - 1) * 9, y - 8 - rise + (i % 2) * 2);
  }
  if (tall) {
    sprite(['  oo  ', ' oooo ', ' oooo ', 'o oo o', '  oo  ', '  oo  '], 11, floor - 11);
    rect(12, floor - 5, 4, 5, '#f5a27a');
    sprite(
      ['    s   ', '  o s o ', '  oosoo ', '  oosoo ', '   oso  ', '   www  ', '  wwwww ', '  wwwww '],
      78,
      floor - 8,
    );
  }
  if (lastMinute !== Math.floor(now.getTime() / 60000) || lastMode !== twelve) {
    lastMinute = Math.floor(now.getTime() / 60000);
    lastMode = twelve;
    clock(now);
  }
}
function update() {
  clearInterval(timer);
  paint();
  timer = setInterval(paint, Locky.motion ? 160 : 10000);
}
addEventListener('locky:update', update);
document.addEventListener('click', (event) => {
  if (Locky.stacked ? event.clientY < 64 : event.clientX > 78) twelve = !twelve;
  else {
    hearts = (hearts % 3) + 1;
    until = Date.now() + 1300;
    setTimeout(paint, 1310);
  }
  paint();
});
