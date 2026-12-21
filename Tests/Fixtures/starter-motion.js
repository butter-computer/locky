// Appended only to temporary starter copies by check-web.zsh. WebKit suspends
// hidden pages, so seek the actual CSS animation timeline between two frames.
(() => {
  function expect(condition, description) {
    if (!condition) throw Error(description);
  }
  const find = (selector) => document.querySelector(selector);
  function tap(x, y) {
    const target = document.elementFromPoint(x, y);
    target.dispatchEvent(new MouseEvent('click', { bubbles: true, clientX: x, clientY: y }));
  }
  function motion(selector) {
    const element = find(selector);
    const movement = element.getAnimations().find((a) => a.effect.getTiming().iterations === Infinity);
    expect(movement && movement.playState === 'running', selector + ' missing idle loop');
    movement.currentTime = 0;
    const first = getComputedStyle(element).transform;
    movement.currentTime = 630;
    expect(getComputedStyle(element).transform !== first, selector + ' frame did not change');
    document.documentElement.dataset.motion = 'off';
    expect(getComputedStyle(element).animationPlayState === 'paused', selector + ' ignored reduced motion');
    document.documentElement.dataset.motion = 'on';
  }

  addEventListener(
    'locky:update',
    () => {
      const name = Object.keys(Locky.sources)[0];
      const now = Math.floor(Date.now() / 1000);
      const day = { utc_offset_seconds: 0, daily: { sunrise: [now - 60], sunset: [now + 3600] } };
      const results = ['First', 'Second'].map((name) => ({ name, artistName: 'Artist' }));
      const data = {
        weather: {
          current: { temperature_2m: 12, wind_speed_10m: 20 },
          hourly: { temperature_2m: [10, 15] },
        },
        music: { feed: { results } },
        orbit: { latitude: 45, longitude: 0, altitude: 450, velocity: 27000 },
        sea: [{ current: { wave_height: 1 } }, { current: { wave_height: 2 } }],
        sun: [day, day],
      };
      Locky.sources[name] = { status: 'ready', data: data[name] };
      dispatchEvent(new CustomEvent('locky:update', { detail: Locky }));
      switch (name) {
        case 'weather':
          motion('.cloud');
          tap(171, 58);
          expect(find('#reading').textContent === '15', 'forecast selection');
          tap(171, 58);
          expect(find('#reading').textContent === '12', 'current temperature');
          tap(30, 40);
          motion('.rotor');
          break;
        case 'orbit':
          motion('.iss');
          tap(45, 40);
          expect(find('.atlas').clientWidth > 0 && find('.target').style.top === '25%', 'map position');
          tap(135, 40);
          expect(find('small').textContent === 'VELOCITY', 'telemetry');
          break;
        case 'sea':
          motion('#dolphin');
          tap(111, 68);
          expect(find('#dolphin').getAnimations()[0].currentTime < 50, 'jump restart');
          Locky.motion = false;
          document.documentElement.dataset.motion = 'off';
          tap(38, 27);
          tap(140, 32);
          expect(find('strong').textContent === '6.6', 'coast and units');
          break;
        case 'sun':
          motion('.balloon');
          tap(28, 31);
          tap(155, 23);
          expect(
            find('header').textContent === 'San Francisco' && find('small').textContent === 'Daylight today',
            'city and daylight',
          );
          break;
        case 'music':
          motion('.groove');
          tap(96, 14);
          expect(find('span').textContent.includes('AUTO'), 'auto advance');
          tap(137, 40);
          expect(
            find('strong').textContent === 'Second' && !find('span').textContent.includes('AUTO'),
            'manual advance',
          );
          tap(36, 38);
          expect(find('strong').textContent === 'First', 'back');
          break;
        default:
          throw Error('Missing starter checks');
      }
    },
    { once: true },
  );
})();
