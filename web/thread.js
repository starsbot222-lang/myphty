/* The red thread: it ties together those who are meant to meet. It starts in the hand of somebody
 * on a hill at night, runs over the sea and through a city, writes her name in the sky, and ends
 * in her hand; there it winds into a heart. With "yes" it goes around the two of them.
 * It is made with the tools of paris.js, which has to be loaded first.
 */
(function () {
  'use strict';
  var K = window.loveKit, M = K.math, G = K.shaders, Scene = K.Scene, Cloud = K.Cloud, Random = K.Random;
  var clamp = M.clamp, mix = M.mix, smooth = M.smooth, mix3 = M.mix3, add = M.add, sub = M.sub, mul = M.mul, unit = M.unit, cross = M.cross, bell = M.bell;
  var move = M.move, turnY = M.turnY, chain = M.chain, put = M.put, times = M.times;
  var PI = Math.PI;

  // ---- When, in seconds after the press ----

  var SEA = 3.4, CITY = 7.4, CHORUS = 11.8, MEET = 18.0, STAY = 30;
  var YES = 1e5; // far away, as nobody knows when she says it
  var PARTS = [0, SEA, CITY, CHORUS, MEET, YES];

  // ---- Where; one is a metre, and it all goes towards -z ----

  var HERE = -722, MOON = [0.030, 0.150]; // the hill where they meet; how far right and up the moon is
  var RED = [1, 0.055, 0.115];
  var LAND = [
    'float land(vec2 p) {',
    '  float d = -p.y, x = abs(p.x), h = -5. + 35. * exp(-(p.x * p.x / 2116. + d * d / 900.)) + 35. * exp(-(p.x * p.x / 2704. + (d - 722.) * (d - 722.) / 1156.));',
    '  h += 7.5 * smoothstep(400., 416., d) * (1. - smoothstep(636., 660., d));',
    '  h += (30. + 62. * (.5 + .5 * sin(p.x * .021 + d * .017)) * (.5 + .5 * sin(d * .031 - p.x * .012))) * smoothstep(95., 240., x) * smoothstep(70., 210., d) * (1. - smoothstep(760., 900., d));',
    '  return h + .22 * sin(p.x * .31 + p.y * .17) * sin(p.y * .23 - p.x * .11);',
    '}'].join('\n');
  function landAt(x, z) {
    var d = -z, h = -5 + 35 * Math.exp(-(x * x / 2116 + d * d / 900)) + 35 * Math.exp(-(x * x / 2704 + (d - 722) * (d - 722) / 1156));
    h += 7.5 * smooth(d, 400, 416) * (1 - smooth(d, 636, 660));
    h += (30 + 62 * (0.5 + 0.5 * Math.sin(x * 0.021 + d * 0.017)) * (0.5 + 0.5 * Math.sin(d * 0.031 - x * 0.012))) * smooth(Math.abs(x), 95, 240) * smooth(d, 70, 210) * (1 - smooth(d, 760, 900));
    return h + 0.22 * Math.sin(x * 0.31 + z * 0.17) * Math.sin(z * 0.23 - x * 0.11);
  }

  // Grass and waves: every grain has a place of its own in a square that is repeated without end around the eye.
  var VS_LAND = G.HEAD + G.DOT + LAND + [
    'layout(location=0) in vec4 aR; uniform mat4 uView; uniform vec3 uEye, uTo, uPool; uniform vec2 uMoon; uniform float uTime, uShow, uBox, uSmall; out vec4 vC;',
    'void main() {',
    '  vec2 mid = uEye.xz + normalize(uTo.xz) * uBox * .44, g = mid + mod(aR.xy * uBox - mid, uBox) - uBox * .5;',
    '  float h = land(g), r = aR.z, s = aR.w, ahead = uEye.z - g.y; vec2 k = abs(g - mid) / uBox * 2.;',
    '  float aside = 0.; if (h <= 0. && r > .50 && ahead > 0.) { aside = (g.x - mid.x) / uBox * 2.; g.x = uEye.x + uMoon.x * ahead + aside * (2. + .13 * ahead); h = land(g); k.x = 0.; if (h > 0.) k.y = 2.; }', // many of them lie where the moon is mirrored
    '  float far = length(uEye.xz - g);',
    '  float edge = (1. - smoothstep(.8, 1., max(k.x, k.y))) * smoothstep(uSmall * .30, uSmall * .55 + .01, far) * (1. - smoothstep(.45, 1., abs(aside))); vec3 c, p; float light = 1., size = .05;',
    '  if (h > 0.) {',
    '    float e = .4 + far * .01; vec3 n = normalize(vec3(h - land(g + vec2(e, 0.)), e, h - land(g + vec2(0., e))));',
    '    float tall = s * s * .34 * smoothstep(60., 10., far); p = vec3(g.x, h + tall, g.y); p.x += tall * .6 * sin(uTime * 1.3 + g.x * .5 + g.y * .3);', // blades of grass in the wind
    '    vec3 eye = normalize(uEye - p); float face = smoothstep(-.08, .10, dot(n, eye)), back = pow(1. - clamp(dot(n, eye), 0., 1.), 3.);',
    '    float lit = max(dot(n, normalize(vec3(uMoon.x, .34, -.9))), 0.);',
    '    c = mix(vec3(.050, .075, .130), vec3(.085, .100, .135), r) * (.55 + 1.5 * lit) + vec3(.34, .31, .33) * (back * .35 + s * s * .22 * smoothstep(60., 10., far)) * (.3 + lit);',
    '    c = mix(c, vec3(.05, .06, .11), smoothstep(150., 700., far)); light = mix(face, 1., smoothstep(20., 5., far)); size = .020 + .022 * s;',
    '    vec2 q = g - uPool.xy; c += vec3(1., .09, .13) * uPool.z * exp(-dot(q, q) * .22) * (.3 + s);',
    '  } else {',
    '    float w = .34 * sin(g.x * .11 + g.y * .19 + uTime * 1.1) + .22 * sin(g.x * .37 - g.y * .23 + uTime * 1.7) + .10 * sin(g.x * .9 + g.y * 1.1 + uTime * 2.6); p = vec3(g.x, w, g.y);',
    '    float deep = max(1., uEye.z - g.y), side = (g.x - uEye.x - uMoon.x * deep) / (1.2 + .050 * deep), path = exp(-side * side);',
    '    float glint = pow(max(0., sin(uTime * (1.2 + 2.6 * r) + s * 60. + g.x)), 9.);',
    '    c = vec3(.030, .050, .100) * (.8 + .8 * w) + vec3(.16, .18, .24) * glint * .35 + vec3(1., .86, .74) * path * (.16 + 1.6 * glint); size = .05 + .05 * s;',
    '    float town = smoothstep(150., 0., abs(d_(g))) * step(-412., g.y); c += vec3(1., .52, .22) * town * glint * .22;',
    '  }',
    '  vec4 q4 = uView * vec4(p, 1.); gl_Position = q4; vec2 s2 = dot_(max(size * uPx / max(q4.w, .1), uLeast * (.85 + .5 * s)), q4.w); gl_PointSize = s2.x;',
    '  vC = vec4(c * 1.9 * light * edge * uShow * s2.y * smoothstep(.5, 2., q4.w), 1.);',
    '}'].join('\n').replace('abs(d_(g))', 'abs(g.y + 400.)');

  // What is dark and hides what lies behind it: the land, the houses.
  var VS_DARK = G.HEAD + 'layout(location=0) in vec3 aP; uniform mat4 uView; uniform vec3 uEye; out vec4 vC; out float vY; void main() { vec4 q = uView * vec4(aP, 1.); gl_Position = q; vY = aP.y; vC = vec4(mix(vec3(.0035, .0045, .010), vec3(.014, .014, .032), smoothstep(60., 700., q.w)), 1.); }';
  var FS_DARK = G.HEAD + 'in vec4 vC; in float vY; out vec4 o; void main() { if (vY < -.4) discard; o = vC; }';

  // The thread: two strands wound around each other, with a light that runs along it.
  var VS_THREAD = G.HEAD + G.DOT + [
    'layout(location=0) in vec3 aP; layout(location=1) in vec3 aT; layout(location=2) in vec4 aR;', // a place, the way it runs there; how far along (0 to 1, and in metres), its strand, chance
    'uniform mat4 uView, uModel; uniform vec3 uEye; uniform float uTime, uShow, uFrom, uTil, uWave, uThick, uPulse, uMany, uLong; out vec4 vC;',
    'void main() {',
    '  float s = aR.x, m = aR.y, st = floor(aR.z), r = fract(aR.z), q = aR.w; vec3 t = normalize(aT), a = normalize(cross(t, vec3(.12, 1., .07))), b = cross(a, t);',
    '  float turn = m / uThick * .42 + st * 3.1416, loose = step(.86, r), w = uThick * mix(.62 + .5 * q, 1.5 + 2.6 * q, loose), t2 = turn + (q - .5) * mix(1.9, 6., loose);',
    '  vec3 p = aP + (a * cos(t2) + b * sin(t2)) * w;',
    '  float ends = smoothstep(0., .02, s) * smoothstep(1., .98, s); p += uWave * ends * vec3(sin(m * .09 + uTime * .9) + .4 * sin(m * .31 - uTime * 1.4), .7 * sin(m * .07 - uTime * .8) + .3 * sin(m * .27 + uTime * 1.3), 0.);',
    '  p = (uModel * vec4(p, 1.)).xyz; vec4 q4 = uView * vec4(p, 1.); gl_Position = q4;',
    '  vec2 d = dot_(uThick * (.55 + .7 * q) * uPx / max(q4.w, .05), q4.w); gl_PointSize = max(d.x, uLeast * 1.15);',
    '  float crowd = uMany * max(d.x, uLeast * 1.15) * q4.w / uPx, run = fract(m / uLong - uTime * uPulse), lit = exp(-run * 9.) + .6 * exp(-(1. - run) * 60.);', // how many lie on one another
    '  float round_ = .62 + .38 * sin(t2 - .7), on = smoothstep(uFrom - .001, uFrom + .002, s) * step(s, uTil), tip = exp(-max(0., uTil - s) * 90.) * step(uTil, .9995);',
    '  vec3 c = mix(vec3(1., .035, .085), vec3(1., .30, .30), q * q * .45) * (.75 + .5 * round_); c = mix(c, vec3(1., .62, .52), clamp(lit * .75 + tip, 0., 1.));',
    '  vC = vec4(c * (1. + 2.0 * lit + 4. * tip) * mix(1., .30, loose) * 1.55 / max(1., crowd * .55) * on * uShow * max(d.y, .35) * smoothstep(.15, .9, q4.w), 1.);',
    '}'].join('\n');

  // Her name, which the thread writes from one side to the other.
  var VS_TELL = G.HEAD + G.DOT + [
    'layout(location=0) in vec2 aP; layout(location=1) in vec4 aR; uniform mat4 uView, uPlane; uniform vec3 uBounds; uniform float uT, uGo, uTime, uShow, uSize; out vec4 vC;',
    'void main() {',
    '  float x = (aP.x - uBounds.x) / (uBounds.y - uBounds.x), at = x * 1.5 + .22 * aR.x, k = clamp((uT - at) / .55, 0., 1.), e = k * k * (3. - 2. * k);',
    '  float pen = clamp(uT / 1.5, 0., 1.), back = 1. - e; vec2 from = vec2(mix(uBounds.x, uBounds.y, clamp(x - .10, 0., 1.)) - .8, aP.y * .3 - .5 * sin(x * 7.));',
    '  vec2 p = mix(from, aP, e) + .010 * sin(uTime * 1.5 + aR.xy * 50.); float a = aR.y * 6.2832; p += back * e * 1.6 * vec2(cos(a + uT * 3.), sin(a + uT * 3.));',
    '  float go = clamp((uGo - .9 * aR.z) / 1.1, 0., 1.); p += go * go * vec2(cos(a) * 2.2, -6. - 4. * aR.x);', // and then falls down to the two
    '  vec4 q = uView * uPlane * vec4(p, 0., 1.); gl_Position = q; vec2 d = dot_(uSize * (.55 + .8 * aR.w * aR.w), mix(q.w, uFocus.x, .999)); gl_PointSize = d.x;',
    '  float wave = pow(max(0., sin(aP.x * 1.1 - aP.y * .5 - uTime * 2.)), 12.), new_ = exp(-max(0., uT - at - .3) * 1.6);',
    '  vec3 c = mix(vec3(1., .10, .16), vec3(1., .80, .76), .12 + .80 * aR.w * aR.w); c = mix(c, vec3(1., .90, .82), clamp(wave * .6 + new_ * .6, 0., 1.));',
    '  vC = vec4(c * (1.95 + .6 * wave + 1.1 * new_) * smoothstep(0., .3, k) * (1. - go) * (.85 + .15 * sin(uTime * (1. + 3. * aR.x) + a * 8.)) * uShow * d.y, 1.);',
    '}'].join('\n');

  // ---- What it is built of ----

  /** A curve through points, evenly cut: places, ways, and how far along each is. */
  function spline(P, step) {
    var out = [], far = 0, last = null, i, k;
    function at(i) { return P[clamp(i, 0, P.length - 1)]; }
    for (i = 0; i < P.length - 1; i++) {
      var a = at(i - 1), b = at(i), c = at(i + 1), d = at(i + 2), n = Math.max(6, Math.ceil(Math.hypot.apply(null, sub(c, b)) / step));
      if (i === 0) a = add(b, sub(b, c)); if (i === P.length - 2) d = add(c, sub(c, b));
      for (k = 0; k < n + (i === P.length - 2 ? 1 : 0); k++) {
        var t = k / n, p = [0, 1, 2].map(function (j) { return 0.5 * (2 * b[j] + (c[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t * t + (3 * b[j] - a[j] - 3 * c[j] + d[j]) * t * t * t); });
        if (last) far += Math.hypot.apply(null, sub(p, last)); last = p; out.push([p, far]);
      }
    }
    return { at: out, long: far };
  }
  /** Dots along it, `many(m)` for each metre. */
  function spin(line, n, r, near) {
    var d = new Float32Array(n * 10), j = 1, L = line.long;
    for (var i = 0; i < n; i++) {
      var k = (i + r()) / n, m = near ? k < near[0] ? k / near[0] * near[1] : near[1] + (k - near[0]) / (1 - near[0]) * (L - near[1]) : k * L;
      while (j < line.at.length - 1 && line.at[j][1] < m) j++;
      var a = line.at[j - 1], b = line.at[j], q = (m - a[1]) / (b[1] - a[1] || 1), p = mix3(a[0], b[0], q), t = unit(sub(b[0], a[0]));
      if (j > 1 && j < line.at.length - 1) t = unit(sub(line.at[j + 1][0], line.at[j - 2][0]));
      d.set([p[0], p[1], p[2], t[0], t[1], t[2], m / L, m, Math.floor(r() * 2) + r() * 0.999, r()], i * 10);
    }
    return d;
  }

  /** The houses: o.lights, a cloud of windows, and o.walls, dark boxes behind them. */
  function buildCity(c) {
    var r = c.rnd, walls = [], x, z, i, s;
    function house(x, z, w, d, h) {
      var y = landAt(x, z) - 1, tone = r(), warm = tone < 0.72 ? mix3([1, 0.62, 0.28], [1, 0.80, 0.52], r()) : mix3([0.62, 0.76, 1], [0.9, 0.95, 1], r()), busy = 0.18 + 0.36 * r(), a = w / 2 - 0.06, b = d / 2 - 0.06;
      var v = [[x - a, z - b], [x + a, z - b], [x + a, z + b], [x - a, z + b]];
      for (i = 0; i < 4; i++) { var p = v[i], q = v[(i + 1) % 4]; walls.push(p[0], y, p[1], q[0], y, q[1], q[0], y + h, q[1], p[0], y, p[1], q[0], y + h, q[1], p[0], y + h, p[1]); }
      walls.push(x - a, y + h, z - b, x + a, y + h, z - b, x + a, y + h, z + b, x - a, y + h, z - b, x + a, y + h, z + b, x - a, y + h, z + b);
      [[1, 0, d], [-1, 0, d], [0, 1, w]].forEach(function (n) { // nobody sees them from behind
        var cols = Math.max(2, Math.round(n[2] / 2.1)), rows = Math.max(2, Math.round(h / 2.9)), dark = 0;
        for (var j = 0; j < rows; j++) for (var k = 0; k < cols; k++) {
          if (r() < 0.25) dark = r() < 0.5 ? 1 : 0; if (r() > busy * (dark ? 0.5 : 1.35)) continue;
          var along = ((k + 0.5) / cols - 0.5) * n[2] * 0.9, up = y + 1.6 + (j + 0.5) / rows * (h - 2);
          for (s = 0; s < 2; s++) c.dot([x + n[0] * w / 2 + (n[1] ? along : 0), up + (s - 0.5) * 0.5, z + n[1] * d / 2 + (n[0] ? along : 0)], [n[0], 0, n[1]], r() < 0.12 ? [0.7, 0.85, 1] : warm, 0.55 + 0.9 * r() * r(), 0.72, 0, 0.02);
        }
      });
      for (i = 0; i < 26; i++) c.dot([x + (r() - 0.5) * w, y + h, z + d / 2], null, warm, 0.25, 0.35); // the edge of the roof
      if (h > 52) for (i = 0; i < 3; i++) c.dot([x, y + h + 2 + i * 1.6, z], null, [1, 0.10, 0.08], 1.3, 0.9, 0, 1);
    }
    for (z = -424; z > -634; z -= 17) for (x = -238; x < 240; x += 17) {
      var px = x + (r() - 0.5) * 6, pz = z + (r() - 0.5) * 5; if (Math.abs(px) < 17) continue;
      var mid = Math.exp(-px * px / 9000), tall = 9 + 12 * r() + (18 + 46 * Math.pow(r(), 1.6)) * mid * (Math.abs(px) < 26 ? 0.62 : 1);
      if (landAt(px, pz) > 20 || r() < 0.06) continue;
      house(px, pz, 8 + 5 * r(), 8 + 5 * r(), tall);
    }
    for (i = 0; i < 2600; i++) { // streets, and the lamps along the water
      var k = r(), lane = Math.round((r() - 0.5) * 26) * 17 + 8.5; z = -416 - 220 * k;
      if (i % 4 === 0) c.dot([(r() - 0.5) * 420, 3.4, -413], null, [1, 0.66, 0.32], 1.0, 0.8, 0, 0.1);
      else if (i % 4 === 1) c.dot([-11.5 * (i % 8 < 4 ? 1 : -1), 5.5, -418 - 9 * Math.floor(k * 24)], null, [1, 0.70, 0.38], 1.2, 0.9, 0, 0.05);
      else if (i % 4 === 2) c.dot([(r() < 0.5 ? -3.4 : 3.4) + (r() - 0.5) * 1.5, 3.2, z], null, r() < 0.5 ? [1, 0.12, 0.06] : [1, 0.93, 0.8], 0.9, 0.55);
      else c.dot([(r() - 0.5) * 440, 3.6, -424 - Math.floor(k * 12) * 17 + 8.5], null, [1, 0.62, 0.30], 0.8, 0.7, 0, 0.1);
    }
    return new Float32Array(walls);
  }

  // ---- The two of them ----

  function still(at, to, back, bend) { return { rest: [0, 0, 0], at: at, to: to, back: back, bend: bend, mix: 1 }; }
  var STAND = [{ at: [-0.02, 0.085, 0.10], bend: [1, 0, 0], turn: 0 }, { at: [0.03, 0.085, -0.10], bend: [1, 0, 0], turn: 0 }];
  /** Him alone, the end of the thread in his hand; he looks towards his own +x. */
  function poseAlone(t) {
    var b = 0.004 * Math.sin(t * 1.9);
    return K.pose({ hips: [0, 0.975 + b, 0], lean: 0.02, neck: 0.60, long: [0.28, 0.25], shoulder: [0.425, 0.183], tilt: 0.05 + 0.03 * Math.sin(t * 0.6), nod: 0.10, feet: STAND,
      hands: [still([0.27, 1.16 + 2 * b, 0.39], [0.7, 0.35, 0.3], [0.2, 0.3, 1], [-0.3, -1, 0.5]), still([0.05, 0.76 + b, -0.26], [0.1, -1, 0], [0.3, 0, -1], [-0.5, -0.2, -0.6])] });
  }
  /** Both, `apart` from each other and hand in hand; at near 1 in each other's arms. */
  function poseBoth(t, near) {
    var b = 0.004 * Math.sin(t * 1.9), sway = 0.02 * Math.sin(t * 0.9), A = mix(0.92, 0.36, near);
    function two(p, q) { return mix3(p, q, near); }
    return [A, K.pose({
      hips: [0, 0.975 + b, 0], lean: mix(0.02, 0.0, near), neck: 0.60, long: [0.28, 0.25], shoulder: [0.425, 0.183], tilt: 0.04 + 0.16 * near + sway, nod: 0.12 + 0.05 * near, feet: STAND,
      hands: [still(two([A / 2 - 0.015, 1.36 + b, 0.05], [0.33, 1.22, 0.10]), two([0.45, 0.9, 0], [0.5, 0.1, -0.9]), two([-0.5, 0.3, 0.7], [0.9, 0, 0.5]), [-0.2, -1, 0.7]), still(two([0.08, 0.77 + b, -0.25], [0.33, 1.06, -0.13]), two([0.1, -1, 0], [0.5, 0.1, 0.9]), two([0.3, 0, -1], [0.9, 0, -0.5]), [-0.4, -0.6, -0.8])]
    }), K.pose({
      hips: [0, 0.915 + b, 0], lean: 0.02 + 0.05 * near, neck: 0.575, long: [0.255, 0.235], shoulder: [0.405, 0.132], tilt: -0.05 - 0.22 * near + sway, nod: -0.06 + 0.16 * near, sway: 0.05 * Math.sin(t * 1.3) + sway,
      hands: [still(two([0.06, 0.73, 0.25], [0.33, 1.42, 0.13]), two([0.05, -1, 0], [0.8, 0.1, -0.6]), two([0.3, 0, 1], [0.2, 1, 0.4]), [0, -0.7, 1]), still(two([A / 2 - 0.015, 1.34 + b, -0.04], [0.33, 1.38, -0.13]), two([0.45, 0.9, 0], [0.8, 0.1, 0.6]), two([-0.5, 0.3, -0.7], [0.2, 1, -0.4]), [-0.1, -1, -0.7])]
    })];
  }

  // ---- The scene ----

  function Thread(options) { Scene.call(this, options); this.turned = 0; }
  Thread.prototype = Object.create(Scene.prototype);

  Thread.prototype.steps = function* () {
    var gl = this.gl, me = this, o = this.options, c, i, j, r = Random(41);
    this.half = gl.getExtension('EXT_color_buffer_float') || gl.getExtension('EXT_color_buffer_half_float');
    gl.getExtension('OES_texture_float_linear');
    var P = { dust: [G.VS_DUST, G.FS_DUST], solid: [G.VS_DUST, G.FS_SOLID], ground: [VS_LAND, G.FS_DUST], dark: [VS_DARK, FS_DARK], rope: [VS_THREAD, G.FS_DUST], telling: [VS_TELL, G.FS_DUST], number: [G.VS_NUMBER, G.FS_DUST], snow: [G.VS_SNOW, G.FS_DUST], glow: [G.VS_GLOW, G.FS_GLOW], sky: [G.VS_FLAT, G.FS_SKY], veil: [G.VS_FLAT, G.FS_VEIL], blur: [G.VS_FLAT, G.FS_BLUR], show: [G.VS_FLAT, G.FS_SHOW] };
    Object.keys(P).forEach(function (k) { me[k] = me.program(P[k][0], P[k][1]); });
    this.quad = this.load(new Float32Array([-0.5, -0.5, 0.5, -0.5, -0.5, 0.5, 0.5, 0.5]), [2]);
    function make(seed, build) { var c = new Cloud(seed); build(c); return me.cloud(c); }
    function chance(n) { var d = new Float32Array(n * 4); for (var i = 0; i < d.length; i++) d[i] = r(); return me.load(d, [4]); }
    this.man = make(10, K.buildMan); yield;
    this.grains = chance(64000); this.air = chance(1400); yield;
    this.stars = make(4, function (c) { for (i = 0; i < 3000; i++) { var a = -PI / 2 + (c.rnd() - 0.5) * 3.6, b = Math.asin(c.rnd() * 0.99), k = Math.pow(c.rnd(), 3.5); c.dot([Math.cos(a) * Math.cos(b) * 1400, Math.sin(b) * 1400, Math.sin(a) * Math.cos(b) * 1400], null, mix3([0.72, 0.82, 1], [1, 0.84, 0.70], c.rnd()), 0.22 + 1.1 * k, 2.2 + 5 * k, 0, 0.35); } });
    this.moon = make(5, function (c) {
      for (i = 0; i < 11000; i++) {
        var a = i * 2.399963, q = Math.sqrt((i + 0.5) / 11000), x = Math.cos(a) * q, y = Math.sin(a) * q, sea = 0;
        [[-0.30, 0.34, 0.34], [0.22, 0.42, 0.24], [0.42, 0.10, 0.20], [-0.48, -0.08, 0.26], [-0.10, -0.06, 0.20], [0.10, -0.52, 0.16]].forEach(function (m) { sea += Math.exp(-((x - m[0]) * (x - m[0]) + (y - m[1]) * (y - m[1])) / m[2] / m[2] * 1.6); });
        c.dot([x, y, 0], null, mix3([1, 0.90, 0.78], [0.74, 0.62, 0.60], clamp(sea, 0, 1)), (0.95 - 0.45 * clamp(sea, 0, 1)) * (0.72 + 0.28 * Math.sqrt(1 - q * q)) * (0.8 + 0.4 * c.rnd()), 0.020, 0, 0);
      }
    }); yield;

    // The land as a dark cloth.
    var A = 130, B = 226, v = new Float32Array((A + 1) * (B + 1) * 3), e = new Uint32Array(A * B * 6), k = 0;
    for (j = 0; j <= B; j++) { for (i = 0; i <= A; i++) { var x = (i - A / 2) * 4, z = 60 - j * 4; v.set([x, landAt(x, z) - 0.32, z], (j * (A + 1) + i) * 3); } if (j % 40 === 0) yield; }
    for (j = 0; j < B; j++) for (i = 0; i < A; i++) { var q = j * (A + 1) + i; e.set([q, q + 1, q + A + 1, q + 1, q + A + 2, q + A + 1], k); k += 6; }
    this.cloth = this.load(v, [3]); gl.bindVertexArray(this.cloth.vao); gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, e, gl.STATIC_DRAW); gl.bindVertexArray(null); this.cloth.many = e.length; yield;

    // The thread, from his hand to the sky.
    var top = landAt(0, 0) - 0.03, M0 = this.his = chain(move([0, top, 0]), turnY(PI / 2)), hand = put(M0, [0.30, 1.20, 0.40]);
    this.way = spline([hand, add(hand, [0.14, -0.30, -0.9]), add(hand, [0.50, -0.62, -2.4]), [1.55, top + 0.30, -4.8], [1.9, top + 0.02, -8.5], [1.6, top - 0.15, -14], [0.7, top - 0.6, -22], [-0.7, top - 1.4, -33], [-1.5, top - 2.2, -46], [-0.6, top - 3.0, -62], [2.0, top - 4.2, -84], [3.4, top - 5.8, -108],
      [0.5, top - 7.6, -138], [-4.2, top - 9.2, -168], [-4.6, top - 10.8, -198], [-0.5, top - 12.2, -228], [4.2, top - 13.4, -258], [4.4, top - 14.4, -288], [0.5, 15, -318], [-3.6, 15, -346], [-4.0, 18, -372], [-0.5, 23.5, -394], [4.5, 30, -414], [6.5, 35, -434],
      [3.5, 38, -452], [-3.5, 40, -466], [-7.5, 44, -480], [-5, 49, -492], [1.5, 50, -498], [7, 46, -497], [8, 40, -490], [3.5, 35, -484], [-3, 34, -488], [-7, 37, -502], [-6, 43, -520], [-2, 54, -540], [-4, 74, -566], [-14, 102, -596], [-30, 134, -628], [-47, 160, -660]], 0.8);
    this.thread = this.load(spin(this.way, 42000, r, [0.26, 24]), [3, 3, 4]); this.thread.each = 42000 * 0.74 / (this.way.long - 24); yield;
    for (var wait = this.compiled(); !wait.next().done;) yield;
    this.covered = true; yield;

    this.girl = make(11, K.buildGirl); yield;
    c = new Cloud(7); var walls = buildCity(c); this.walls = this.load(walls, [3]); yield;
    this.lights = this.cloud(c); yield;

    // The heart: from his hand up, all around, and down to hers. And what goes around the two.
    var H = [], S = 1.02, up = 2.02 + 1.0625 * S;
    H.push([-0.03, 1.37, 0.03], [-0.045, 1.55, 0.03], [-0.025, 1.78, 0.02]);
    for (i = 0; i <= 44; i++) { var a = PI + 0.03 + i / 44 * (2 * PI - 0.06), s = Math.sin(a); H.push([S * s * s * s, up + S * (13 * Math.cos(a) - 5 * Math.cos(2 * a) - 2 * Math.cos(3 * a) - Math.cos(4 * a)) / 16, 0.05 * Math.cos(a)]); }
    H.push([0.025, 1.78, -0.02], [0.045, 1.55, -0.02], [0.03, 1.37, -0.02]);
    var line = spline(H, 0.03); this.heart = this.load(spin(line, 12000, r), [3, 3, 4]); this.heart.long = line.long; yield;
    var W = []; for (i = 0; i <= 120; i++) { var u = i / 120, b = -PI / 2 + u * 2 * PI * 2.75, w = mix(1.0, 0.52, smooth(u, 0, 0.55)) + 0.1 * u; W.push([Math.cos(b) * w, 0.12 + 1.50 * u, Math.sin(b) * w * 0.85]); }
    line = spline(W, 0.05); this.round = this.load(spin(line, 15000, r), [3, 3, 4]); this.round.long = line.long; yield;

    // Her name.
    var spots = K.letters(o.name, 13000, 6.6, 3.0, r), at = spots.at, d = new Float32Array(at.length * 6), lo = 9, hi = -9;
    at.forEach(function (p, i) { lo = Math.min(lo, p[0]); hi = Math.max(hi, p[0]); d.set([p[0], p[1], r(), r(), r(), r()], i * 6); });
    this.name = this.load(d, [2, 4]); this.nameGap = clamp(spots.gap, 0.02, 0.07); this.bounds = [lo, hi]; yield;
    for (i = 0; i < 6; i++) { this.draw([1, 5, 9, 13, 21, YES + 3][i], 0, true); yield; } // so that the graphics card loads it all now
    this.ready = true;
  };

  // Time; where the eye is; yaw and pitch (down); how far up the picture is moved. The first and the last follow from the hills.
  var A0 = landAt(0, 0), B0 = landAt(0, HERE);
  var FLIGHT = [
    [0, 0.55, A0 + 1.95, 8.6, 0.00, 0.00, -0.24],
    [1.1, 0.60, A0 + 1.95, 7.4, 0.00, 0.00, -0.22],
    [2.5, 0.8, A0 + 2.9, -3, 0.00, 0.10, -0.12],
    [3.6, 0.2, A0 + 2.6, -38, 0.00, 0.12, -0.06],
    [4.8, 0, A0 - 0.6, -110, 0.00, 0.10, -0.06],
    [7.0, 0, A0 - 8, -290, 0.00, 0.05, -0.10],
    [8.4, 0, 40, -395, 0.00, 0.10, -0.06],
    [10.0, 0, 52, -455, 0.00, 0.06, -0.20],
    [CHORUS, 0, 57, -490, 0.00, 0.00, -0.50],
    [16.6, 0, 60, -520, 0.00, 0.00, -0.50],
    [18.4, 0, 52, -650, 0.00, 0.10, -0.20],
    [20.2, 0, B0 + 2.0, HERE + 9.0, 0.00, 0.00, -0.08],
    [30, 0, B0 + 1.9, HERE + 7.0, 0.00, 0.00, -0.08]
  ];
  Thread.prototype.look = function (T, yes, time, aspect) {
    var tall = aspect < 1 ? 0.62 : 0.44, wide = tall * aspect;
    if (!this.path) { var when = FLIGHT.map(function (v) { return v[0]; }); this.path = [1, 2, 3, 4, 5, 6].map(function (k) { return K.curve(when, FLIGHT.map(function (v) { return v[k]; })); }); }
    var p = this.path.map(function (f) { return f(T); }), eye = [p[0] + 0.05 * Math.sin(time * 0.4), p[1] + 0.04 * Math.sin(time * 0.5), p[2]], fly = bell(T - 6, 3.4);
    if (aspect > 1) { eye[2] += T < 2.5 ? -1.6 * (1 - smooth(T, 1.1, 2.5)) : 2.0 * smooth(T, 18.4, 20.2); p[5] *= 0.8; }
    if (yes >= 0) eye[2] -= 0.9 * smooth(yes, 0.4, 5);
    var yaw = p[3] + 0.010 * Math.sin(time * 0.23) + 0.035 * fly * Math.sin(T * 1.1), pitch = p[4] + 0.004 * Math.sin(time * 0.31), roll = 0.05 * fly * Math.cos(T * 1.1), shift = p[5] + this.raise * 1.9;
    var f = [-Math.sin(yaw) * Math.cos(pitch), -Math.sin(pitch), -Math.cos(yaw) * Math.cos(pitch)], r = [Math.cos(yaw), 0, -Math.sin(yaw)], u = cross(r, f);
    r = add(mul(r, Math.cos(roll)), mul(u, Math.sin(roll))); u = cross(r, f);
    var view = new Float32Array([r[0], u[0], -f[0], 0, r[1], u[1], -f[1], 0, r[2], u[2], -f[2], 0, -M.dot(r, eye), -M.dot(u, eye), M.dot(f, eye), 1]), n = 0.3, z = 1700;
    this.view = times(new Float32Array([1 / wide, 0, 0, 0, 0, 1 / tall, 0, 0, 0, -shift, (z + n) / (n - z), -1, 0, 0, 2 * z * n / (n - z), 0]), view);
    this.shift = shift; this.eye = eye; this.right = r; this.up = u; this.to = f; this.tan = [wide, tall]; this.px = this.h / 2 / tall;
    this.far = T < 2 ? 9 : T < 18.6 ? 60 : mix(60, 10, smooth(T, 18.6, 20)); this.lens = T < 3 || T > 19 ? 0.0028 : 0.02; this.at = add(eye, mul(f, this.far));
  };

  Thread.prototype.draw = function (t, time, unseen) {
    var gl = this.gl, canvas = this.canvas, dpr = Math.min(window.devicePixelRatio || 1, 2) * this.fine, a, me = this, i;
    var w = Math.max(2, Math.round((canvas.clientWidth || 390) * dpr)), h = Math.max(2, Math.round((canvas.clientHeight || 780) * dpr));
    if (unseen) { w = 64; h = 128; }
    if (canvas.width !== w || canvas.height !== h) { canvas.width = w; canvas.height = h; }
    this.room(w, h);
    this.time = time; this.least = Math.max(1.6, 1.15 * Math.min(w / 390, h / 780)); this.raise = (this.mood || {}).raise || 0;
    var yes = t >= YES ? t - YES : -1, T = yes >= 0 ? STAY : Math.max(0, t), eye;
    this.look(T, yes, time, w / h); eye = this.eye;
    var alone = T < 4.2, both = T > 18.0, town = T > 2.6 && T < 20.5 && this.lights, near = yes >= 0 ? smooth(yes, 0.1, 1.7) : 0, grown = smooth(T, 19.4, 22.4), pulse = Math.pow(Math.max(0, Math.sin(time * 3.5)), 8);
    var people = [];
    if (alone) people.push([this.man, poseAlone(time).map(function (m) { return times(me.his, m); })]);
    var mid = move([0, B0 - 0.03, HERE]);
    if (both && this.girl) { var p2 = poseBoth(time, near), A = p2[0]; people.push([this.man, p2[1].map(function (m) { return chain(mid, move([-A / 2, 0, 0]), m); })], [this.girl, p2[2].map(function (m) { return chain(mid, move([A / 2, 0, 0]), turnY(PI), m); })]); }
    var seen = alone ? 1 : smooth(T, 18.9, 19.7);
    function figures(a) { me.light(a, [0.3, 0.55, 0.5], [0.62, 0.52, 0.55], [0.46, 0.42, 0.52], [1.9, 1.5, 1.4]); people.forEach(function (p) { me.paint(a, p[0], { bones: p[1], air: 0.3, show: seen }); }); }

    gl.bindFramebuffer(gl.FRAMEBUFFER, this.pictures[0].f); gl.viewport(0, 0, w, h); gl.disable(gl.BLEND); gl.disable(gl.DEPTH_TEST); gl.depthMask(true); gl.clear(gl.DEPTH_BUFFER_BIT);
    a = this.use(this.sky); gl.uniform3fv(a.uTo, this.to); gl.uniform2fv(a.uTan, this.tan); gl.uniform1f(a.uShift, this.shift); gl.uniform1f(a.uOpen, 1); gl.uniform1f(a.uMidY, 0);
    gl.uniform3f(a.uTop, 0.006, 0.008, 0.024); gl.uniform3f(a.uLow, 0.036, 0.034, 0.072); gl.uniform3f(a.uGround, 0.003, 0.005, 0.012); gl.uniform3f(a.uWarm, 0.10, 0.045, 0.055);
    gl.bindVertexArray(this.quad.vao); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
    gl.enable(gl.DEPTH_TEST); gl.depthFunc(gl.LEQUAL);
    a = this.use(this.dark); gl.bindVertexArray(this.cloth.vao); gl.drawElements(gl.TRIANGLES, this.cloth.many, gl.UNSIGNED_INT, 0);
    if (town) { gl.bindVertexArray(this.walls.vao); gl.drawArrays(gl.TRIANGLES, 0, this.walls.count); }
    gl.enable(gl.BLEND); gl.blendFunc(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA);
    a = this.use(this.solid); gl.uniform1f(a.uSolid, 1); figures(a);

    gl.blendFunc(gl.ONE, gl.ONE); gl.depthMask(false);
    var moon = add(eye, [MOON[0] * 1300, MOON[1] * 1300, -1300]), bright = mix(1, 0.75, smooth(T, 10, 11.5) * (1 - smooth(T, 17, 19)));
    a = this.use(this.dust); gl.uniform1f(a.uSolid, 0); this.light(a, [0, 1, 0], [0, 0, 0], [1, 1, 1], [0, 0, 0]);
    this.paint(a, this.stars, { model: move(eye), show: 1 }); this.paint(a, this.moon, { model: move(moon, 112), size: 112, bright: 1.35 * bright });
    if (town) {
      this.paint(a, this.lights, { bright: 1.15 });
      if (eye[2] > -412) this.paint(a, this.lights, { model: new Float32Array([1, 0, 0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 0.5 * Math.sin(time), 0, 0, 1]), show: 0.28 * (1 - smooth(-eye[2], 330, 405)) }); // in the water
    }
    figures(a);
    this.shine(moon, 420, [1, 0.72, 0.62], 0.34 * bright);

    a = this.use(this.ground); gl.uniform2fv(a.uMoon, MOON); gl.uniform3fv(a.uTo, this.to); gl.uniform1f(a.uShow, 1); gl.bindVertexArray(this.grains.vao);
    gl.uniform3f(a.uPool, 0, alone ? -0.4 : HERE, alone ? 0.10 : 0.16 * grown + 0.10 * near);
    [[22, 0, 1], [110, 20, 1], [520, 100, 0.85], [1500, 480, 0.7]].forEach(function (b, i) { gl.uniform1f(a.uBox, b[0]); gl.uniform1f(a.uSmall, b[1]); if (i === 0 && !(alone || both)) return; gl.drawArrays(gl.POINTS, [0, 30000, 40000, 54000][i], [30000, 10000, 14000, 10000][i]); });

    // The thread.
    a = this.use(this.rope); gl.uniform1f(a.uThick, 0.022); gl.uniformMatrix4fv(a.uModel, false, M.SAME);
    if (T < 18.2) {
      gl.uniform1f(a.uLong, 150); gl.uniform1f(a.uPulse, 0.42); gl.uniform1f(a.uMany, this.thread.each); gl.uniform1f(a.uWave, 0.55 * smooth(T, 2, 4) + 0.05); gl.uniform1f(a.uFrom, 0); gl.uniform1f(a.uTil, mix(0.86, 1, smooth(T, 9.4, 11.2))); gl.uniform1f(a.uShow, 1 - smooth(T, 11.9, 13.2));
      gl.bindVertexArray(this.thread.vao); gl.drawArrays(gl.POINTS, 0, this.thread.count);
    }
    if (both && this.heart) {
      var S = 1 + 0.030 * pulse * grown + 0.10 * near, C = 3.0, low = new Float32Array([S, 0, 0, 0, 0, S, 0, 0, 0, 0, S, 0, 0, 1.37 * (1 - S), 0, 1]);
      gl.uniform1f(a.uThick, 0.024); gl.uniform1f(a.uLong, this.heart.long); gl.uniform1f(a.uPulse, 0.28); gl.uniform1f(a.uMany, this.heart.count / this.heart.long); gl.uniform1f(a.uWave, 0.012); gl.uniform1f(a.uFrom, 0); gl.uniform1f(a.uTil, grown); gl.uniform1f(a.uShow, 1.35 + 0.3 * pulse + 0.5 * near);
      gl.uniformMatrix4fv(a.uModel, false, times(mid, low)); gl.bindVertexArray(this.heart.vao); gl.drawArrays(gl.POINTS, 0, this.heart.count);
      if (yes >= 0) { gl.uniform1f(a.uThick, 0.011); gl.uniform1f(a.uShow, 1.1); gl.uniform1f(a.uLong, this.round.long); gl.uniform1f(a.uPulse, 0.22); gl.uniform1f(a.uMany, this.round.count / this.round.long); gl.uniform1f(a.uTil, smooth(yes, 0.7, 3.4)); gl.uniform1f(a.uWave, 0.02); gl.uniformMatrix4fv(a.uModel, false, mid); gl.bindVertexArray(this.round.vao); gl.drawArrays(gl.POINTS, 0, this.round.count); }
      this.shine([0, B0 + C, HERE - 0.5], 3.4, RED, (0.16 + 0.08 * pulse) * grown + 0.16 * near);
      a = this.use(this.snow); gl.uniform1f(a.uSize, 0.022); gl.uniform3f(a.uMid, 0, B0 + 2.4, HERE); gl.uniform3f(a.uBox, 7, 6, 5); gl.uniform3f(a.uWind, 0.05, 0.16 + 0.16 * near, 0); gl.uniform3fv(a.uC, RED); gl.uniform3f(a.uC2, 1, 0.66, 0.52); gl.uniform4f(a.uBall, 0, 0, 0, 0); gl.uniform1f(a.uShow, 0.9 * grown + 1.3 * near);
      gl.bindVertexArray(this.air.vao); gl.drawArrays(gl.POINTS, 0, Math.floor(this.air.count * (0.35 + 0.65 * near)));
    }
    if (this.name && T > CHORUS - 1.0 && T < 19.5 && yes < 0) {
      // It hangs in the sky, straight in front of the eye.
      a = this.use(this.telling); var far = 62, at = add(add(eye, mul(this.to, far)), mul(this.up, far * this.tan[1] * (0.44 - this.shift))), s = far * Math.min(this.tan[0] / 3.9, this.tan[1] * 0.125), r = this.right, u = this.up, f = this.to;
      gl.disable(gl.DEPTH_TEST); gl.uniformMatrix4fv(a.uPlane, false, new Float32Array([r[0] * s, r[1] * s, r[2] * s, 0, u[0] * s, u[1] * s, u[2] * s, 0, -f[0] * s, -f[1] * s, -f[2] * s, 0, at[0], at[1], at[2], 1]));
      gl.uniform3f(a.uBounds, this.bounds[0], this.bounds[1], 0); gl.uniform1f(a.uT, T - CHORUS + 0.9); gl.uniform1f(a.uGo, T - 17.0); gl.uniform1f(a.uShow, 1); gl.uniform1f(a.uSize, this.nameGap * s * this.px / far * 1.25);
      gl.bindVertexArray(this.name.vao); gl.drawArrays(gl.POINTS, 0, this.name.count);
    }

    gl.disable(gl.DEPTH_TEST);
    var dim = this.dim == null ? 1 : this.dim;
    if (dim < 0.995) { a = this.use(this.veil); gl.blendFunc(gl.ZERO, gl.SRC_COLOR); gl.uniform3f(a.uC, dim, dim, dim); gl.bindVertexArray(this.quad.vao); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4); gl.blendFunc(gl.ONE, gl.ONE); }
    this.inFront(0.42, 0.105);
    this.finish((T > CHORUS && yes < 0 ? 0.03 * Math.exp(-(T - CHORUS) * 3) : 0));
  };

  window.lovePlaces.thread = {
    Scene: Thread, parts: PARTS, over: STAY, hold: 2.6, // the city is not there before that
    rest: function () {}, home: function () {}, run: function () {}
  };
})();
