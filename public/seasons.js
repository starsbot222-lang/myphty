/* A record that plays the four seasons: the needle touches it, mountains and a tree grow out
 * of it, and two sit under the tree while the year goes by. All of it of tiny particles.
 * It is made with the tools of paris.js, which has to be loaded first.
 */
(function () {
  'use strict';
  var K = window.loveKit, M = K.math, G = K.shaders, Scene = K.Scene, Cloud = K.Cloud, Random = K.Random;
  var clamp = M.clamp, mix = M.mix, smooth = M.smooth, mix3 = M.mix3, add = M.add, sub = M.sub, mul = M.mul, unit = M.unit, bell = M.bell, rgb = M.rgb;
  var move = M.move, turnX = M.turnX, turnY = M.turnY, turnZ = M.turnZ, chain = M.chain, put = M.put, times = M.times;
  var PI = Math.PI;

  // ---- When, in seconds after the press ----

  var TOUCH = 1.7, GROWN = 5.0, YEAR0 = 3.8, LONG = 6.5; // the needle is down; the land is there; the first spring; how long a season is
  var CHORUS = 11.8, STAY = 30; // the song's chorus; when the year is over
  var PARTS = [0, YEAR0, YEAR0 + LONG, YEAR0 + 2 * LONG, YEAR0 + 3 * LONG];

  // ---- How large ----

  var DISC = 10, LAND = 7.5, LABEL = 3.7, DECK = -1.1;
  var ARM0 = [12.0, 1.35, -6.4], REACH = 11.6; // where the arm turns, how long it is
  var GRASS = 0, ROCK = 1, PEAK = 2, WATER = 3, FLOWER = 4, BARK = 5, LEAF = 6, PINE = 7, LITTER = 8, GROOVE = 9;

  // Spring, summer, autumn and winter of everything.
  var YEAR = [
    [[0.42, 0.78, 0.24], [0.20, 0.62, 0.15], [0.80, 0.50, 0.14], [0.98, 0.99, 1.00]],
    [[0.38, 0.40, 0.56], [0.46, 0.42, 0.40], [0.56, 0.36, 0.28], [0.66, 0.72, 0.86]],
    [[0.92, 0.95, 1.00], [0.66, 0.62, 0.62], [0.90, 0.82, 0.82], [1.00, 1.00, 1.00]],
    [[0.20, 0.62, 1.00], [0.12, 0.60, 1.00], [0.22, 0.42, 0.80], [0.66, 0.88, 1.00]],
    [[1.00, 0.45, 0.68], [1.00, 0.30, 0.22], [0.90, 0.40, 0.10], [0.80, 0.90, 1.00]],
    [[0.56, 0.36, 0.24], [0.56, 0.36, 0.22], [0.50, 0.30, 0.20], [0.42, 0.34, 0.34]],
    [[1.00, 0.56, 0.76], [0.26, 0.74, 0.16], [1.00, 0.44, 0.07], [0.90, 0.95, 1.00]],
    [[0.14, 0.50, 0.28], [0.10, 0.44, 0.20], [0.16, 0.38, 0.22], [0.62, 0.78, 0.92]],
    [[1.00, 0.66, 0.82], [0.30, 0.66, 0.18], [1.00, 0.42, 0.08], [0.86, 0.93, 1.00]],
    [[0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0]]
  ];
  var PAL = new Float32Array(YEAR.reduce(function (all, m) { return all.concat(m[0], m[1], m[2], m[3]); }, []));
  // The light of each season: from the sun, from the sky, and what the air is like.
  var KEY = [[1.10, 0.95, 0.90], [1.25, 1.08, 0.72], [1.30, 0.86, 0.52], [0.92, 0.98, 1.14]];
  var SKY = [[0.36, 0.30, 0.40], [0.34, 0.34, 0.30], [0.36, 0.26, 0.26], [0.40, 0.46, 0.60]];
  var AIR = [[0.060, 0.020, 0.060], [0.020, 0.045, 0.040], [0.070, 0.026, 0.012], [0.018, 0.040, 0.090]];

  // ---- What the year does to every particle ----

  var VS_YEAR = G.HEAD + G.DOT + [
    'layout(location=0) in vec3 aP; layout(location=1) in vec3 aN; layout(location=2) in vec3 aC; layout(location=3) in vec4 aS;',
    'uniform mat4 uModel, uView; uniform vec3 uEye, uKey, uKeyC, uFill, uRim, uSheen; uniform vec3 uPal[40];',
    'uniform float uTime, uShow, uSolid, uSize, uBright, uYear, uGrow, uPulse;',
    'out vec4 vC;',
    'void main() {',
    '  int m = int(aS.z + .5); float r = aS.y, r2 = fract(r * 57.31), r3 = fract(r * 917.7), wide = length(aP.xz);',
    // The change of season runs over the land like a wave.
    '  float s = max(uYear - wide * .014 - r * .07, 0.), f = fract(s); int now = int(mod(floor(s), 4.)), was = (now + 3) % 4;',
    '  float k = s < 1. ? 1. : smoothstep(0., .22, f);',
    '  vec3 c = mix(uPal[m * 4 + was], uPal[m * 4 + now], k) * aC.x;',
    '  float winter = now == 3 ? k : was == 3 && s >= 1. ? 1. - k : 0., here = 1., gap = aS.x * uSize, light = 1.;',
    '  vec3 p = aP, n = aN; float body = step(1e-6, dot(n, n));',
    '  if (m == 6) {', // leaves: blossoms, green, then they turn and fall, each at its own time
    '    float a = s - floor(s / 4.) * 4. - 2., go = .10 + r2 * 1.02, t = (a - go) * 6.5;',
    '    here = now == 0 ? k * smoothstep(0., .1, .86 - r2) : now == 1 ? mix(smoothstep(0., .1, .86 - r2), 1., k) : 1.;',
    '    if (now == 3) here = smoothstep(.45, .22, f);',
    '    if (a > 0. && t > 0.) {',
    '      float down = min(p.y - .22 - aC.z * .1, t * (1.0 + .5 * r3)), air = step(down, p.y - .24 - aC.z * .1);',
    '      p.y -= down; p.xz += vec2(sin(t * 2.1 + r * 40.), cos(t * 1.7 + r3 * 40.)) * min(t, 2.) * .42 * vec2(1., .7) + vec2(.25, .1) * min(t, 3.);',
    '      light = 1.25; n = vec3(0.); body = 0.;',
    '    } else p += .035 * sin(uTime * 1.3 + aP.yzx * 2. + r * 6.) * vec3(1., .5, 1.);',
    '    if (now == 0) gap *= 1.12; if (now == 2) c = mix(c, r3 < .3 ? vec3(1., .78, .12) : r3 > .8 ? vec3(.85, .12, .06) : c, k);',
    '    if (now == 0) c = mix(c, vec3(1., .93, .96), step(.62, r3) * k);',
    '  } else if (m == 4) {', // flowers of the meadow
    '    here = now == 0 ? k : now == 1 ? 1. : now == 2 ? mix(1., .25, k) : .25 * (1. - k);',
    '    c = aC.y < .34 ? c : aC.y < .67 ? mix(c, vec3(1., .82, .22), .85) : mix(c, vec3(.72, .55, 1.), .85); c *= 1.15; p.xz += .03 * sin(uTime * 1.6 + aP.x * 3.) * step(.1, aP.y);',
    '  } else if (m == 5) c = mix(c, vec3(.92, .96, 1.), winter * smoothstep(.15, .5, aN.y));',
    '  else if (m == 7) c = mix(c, c * .45, winter * smoothstep(.1, -.2, aN.y));',
    '  else if (m == 8) { here = now == 0 ? k * .5 * step(r2, .6) : now == 2 ? smoothstep(r2 * .8, r2 * .8 + .2, f) : now == 1 ? .3 * (1. - k) : 1. - k; if (now == 2 && r3 < .35) c = vec3(.9, .2, .07); }',
    '  else if (m == 3) { float w = sin(aP.z * 5. + aP.x * 3. + uTime * 3.2 * (1. - winter) + r * 2.); light = .75 + .9 * pow(max(w, 0.), 6.); }',
    '  else if (m == 0) { if (now == 2) c = mix(c, r2 < .28 ? vec3(.46, .56, .16) : r2 > .84 ? vec3(.92, .24, .08) : r2 > .66 ? vec3(1., .74, .20) : c, k); c *= .8 + .45 * r3; }',
    // It grows out of the record, from the middle outwards.
    '  float g;',
    '  if (m == 9) g = 1.;',
    '  else if (m == 5 || m == 6) { g = smoothstep(.30, 1., uGrow); p *= mix(.02, 1., g); }',
    '  else { g = clamp(uGrow * 1.9 - wide * .115, 0., 1.); g = 1. - (1. - g) * (1. - g) * (1. - g); p.y = p.y * g; }',
    '  here *= smoothstep(0., .25, g);',
    '  vec3 h = fract(sin(r * vec3(127.1, 311.7, 74.7) * 43.7) * 43758.5453) - .5;',
    '  p = (uModel * vec4(p, 1.)).xyz; if (body > .5) n = normalize(mat3(uModel) * n);',
    '  vec3 e = uEye - p; float far = length(e), fc = dot(n, e / far);',
    '  if (uSolid > .5) p -= n * gap * .9; else if (m != 9) p += gap * h * 1.5;',
    '  vec4 q = uView * vec4(p, 1.); float px = gap * uPx / max(q.w, 1e-4);',
    '  if (m == 9) {', // the grooves shine where they lie across the light
    '    vec2 d = normalize(p.xz); float x = abs(dot(d, uSheen.xy)), y = abs(dot(d, uSheen.yx * vec2(-1., 1.)));',
    '    c = aC * (.34 + 2.2 * pow(x, 26.) + .8 * pow(y, 60.)); c += vec3(1., .55, .35) * 2.2 * exp(-pow((wide - uPulse) * 2.2, 2.)) * step(.01, uPulse) * smoothstep(13., 6., uPulse);',
    '  } else if (body > .5) c = c * (uFill + uKeyC * max(dot(n, uKey), 0.)) + uRim * (.3 + c) * pow(1. - clamp(fc, 0., 1.), 3.);',
    '  else c *= uFill + uKeyC * .62;',
    '  if (uSolid > .5) { gl_PointSize = clamp(px * 3.0 * here, 1., 90.); vC = vec4(c * .16, uShow * (m == 6 ? .045 : m == 5 || m == 1 || m == 2 ? .75 : .45)); vBlur = 0.; if (body < .5 || here < .3) { gl_Position = vec4(2., 2., 2., 1.); return; } }',
    '  else {',
    '    vec2 d = dot_(px * (m == 9 ? .62 : .40 + .46 * r2 * r2), q.w);',
    '    float blink = pow(max(0., sin(uTime * (1.2 + 2. * r) + r * 90.)), 26.);',
    '    gl_PointSize = d.x * (here > .999 ? 1. : sqrt(here));',
    '    vC = vec4(c * light * (.85 + .15 * sin(uTime * (1. + 3. * r) + r * 60.) + aS.w * blink * 3.) * (m == 9 ? 1. : m == 6 ? 1.25 : 2.1) * here * uBright * uShow * d.y * (body > .5 ? smoothstep(-.05, .2, fc) : 1.), 1.);',
    '  }',
    '  gl_Position = q; if (here * uShow < .01) gl_Position = vec4(2., 2., 2., 1.);',
    '}'].join('\n');

  // ---- The land ----

  var PEAKS = [[-1.55, 5.6, 1.7, 2.3], [-1.18, 5.3, 3.3, 3.0], [-0.74, 5.3, 5.2, 3.9], [-0.30, 5.5, 3.8, 3.2], [0.06, 5.6, 4.4, 3.4], [0.46, 5.5, 4.1, 3.2], [0.88, 5.3, 5.6, 4.0], [1.28, 5.4, 3.1, 2.9], [1.60, 5.6, 1.6, 2.2]].map(function (p) {
    return [Math.sin(p[0]) * p[1], -Math.cos(p[0]) * p[1], p[2], p[3]];
  });
  function river(z) { return 3.3 + 0.9 * Math.sin(z * 0.62 + 0.9) - 0.10 * z; }
  function rough(x, z) { return Math.abs(Math.sin(x * 2.3 + Math.sin(z * 1.9) * 1.1)) * 0.6 + Math.abs(Math.sin(z * 3.1 + x * 1.3)) * 0.3 + Math.abs(Math.sin(x * 6.1 - z * 5.3)) * 0.16; }
  function ground(x, z) {
    var r = Math.hypot(x, z), y = 0.16 + 0.10 * Math.sin(x * 0.9 + 1) * Math.cos(z * 0.8), up = 0;
    PEAKS.forEach(function (p) { var d = Math.hypot(x - p[0], z - p[1]) / p[3]; if (d < 1) up = Math.max(up, p[2] * (1 - Math.sqrt(d * d + 0.006) + 0.07)); });
    up *= (0.80 + 0.30 * rough(x, z)) * smooth(r, 2.0, 4.4) * smooth(1.0 - z, 0, 2.5);
    y += up + 0.34 * bell(r, 1.5);
    if (up < 0.5) y -= 0.16 * bell(x - river(z), 0.45) * smooth(z, -4.4, -3.2);
    return y * smooth(LAND - r, 0, 0.5);
  }
  function slope(x, z) { var e = 0.04; return unit([ground(x - e, z) - ground(x + e, z), 2 * e, ground(x, z - e) - ground(x, z + e)]); }

  function buildLand(c) {
    var r = c.rnd, n = 60000, gap = Math.sqrt(PI * LAND * LAND / 30000), i;
    for (i = 0; i < n; i++) {
      var q = Math.sqrt((i + 0.5) / n) * LAND, a = i * 2.399963, x = Math.cos(a) * q, z = Math.sin(a) * q, up = slope(x, z), y = ground(x, z);
      // Steep places need more of them, flat ones fewer.
      if (r() > 0.50 / Math.max(0.28, up[1])) continue;
      var wet = Math.abs(x - river(z)) < 0.30 && z > -4.2 && y < 0.6, high = y + 0.5 * (r() - 0.5);
      var what = wet ? WATER : high > 2.5 ? PEAK : high > 0.9 ? ROCK : GRASS, lift = what === GRASS ? r() * r() * 0.16 : 0;
      c.dot([x, y + lift, z], up, [wet ? 1.1 : 0.72 + 0.4 * r(), 0, 0], 1, gap, what, wet ? 0.7 : what === PEAK ? 0.3 : 0.05);
    }
    for (i = 0; i < 2600; i++) { // what has fallen from the tree
      var b = r() * 2 * PI, d = 0.5 + 2.6 * Math.pow(r(), 0.7), u = Math.cos(b) * d, v = Math.sin(b) * d;
      c.dot([u, ground(u, v) + 0.05, v], null, [1, 0, 0], 1, 0.075, LITTER, 0);
    }
    for (i = 0; i < 260; i++) { // flowers, each of a few dots
      var t = (r() - 0.5) * 2 * 2.3 + PI, w = 2.0 + 5.0 * r(), fx = -Math.sin(t) * w, fz = -Math.cos(t) * w, hue = (Math.sin(fx * 1.1) + Math.cos(fz * 1.3)) * 0.25 + 0.5 + 0.2 * (r() - 0.5);
      if (ground(fx, fz) > 0.5 || Math.abs(fx - river(fz)) < 0.5) continue;
      for (var j = 0; j < 9; j++) { var o = j / 8 * 2 * PI; c.dot([fx + (j ? Math.cos(o) * 0.075 : 0), ground(fx, fz) + 0.24, fz + (j ? Math.sin(o) * 0.075 : 0)], null, [j ? 1 : 1.3, j ? hue : 0.5, 0], 1, 0.085, FLOWER, 0.3); }
    }
    for (i = 0; i < 130; i++) { // firs at the foot of the mountains
      var an = (r() - 0.5) * 3.9, far = 3.3 + 1.9 * r(), px = Math.sin(an) * far, pz = -Math.cos(an) * far, tall = 0.7 + 0.75 * r(), base = ground(px, pz);
      if (base > 1.9 || Math.abs(an) < 0.42 || Math.abs(px - river(pz)) < 0.5) continue;
      for (j = 0; j < 190; j++) {
        var h = Math.pow(r(), 1.5), step = h * 4 % 1, wi = tall * 0.30 * (1 - h) * (0.62 + 0.55 * (1 - step)), o2 = r() * 2 * PI;
        c.dot([px + Math.cos(o2) * wi, base + 0.10 + h * tall, pz + Math.sin(o2) * wi], unit([Math.cos(o2), 0.4 - 0.9 * step, Math.sin(o2)]), [0.7 + 0.5 * r(), 0, 0], 1, 0.075, PINE, 0);
      }
    }
  }

  var TRUNK_R = 0.42, TIPS; // where its leaves grow
  function buildTree(c) {
    var r = c.rnd, tips = [];
    function bark(p, n, u, v) { return [0.62 + 0.5 * Math.pow(0.5 + 0.5 * Math.sin(u * 2 * PI * 7 + v * 6), 2), 0, 0, 1]; }
    function branch(from, way, long, r0, depth) {
      var side = unit([r() - 0.5, 0.15, r() - 0.5]), mid = add(from, add(mul(way, long * 0.5), mul(side, long * 0.14))), to = add(add(from, mul(way, long)), [0, depth > 2 ? 0 : long * 0.06, 0]);
      c.skin(K.tube([from, mid, to], r0, r0 * 0.62), Math.round(60 + long * r0 * 3000), bark, BARK);
      if (depth >= 2) tips.push(to, mix3(mid, to, 0.5));
      if (depth === 5) return;
      var n = depth === 0 ? 5 : depth < 3 ? 3 : 2, spin = r() * 6.28;
      for (var i = 0; i < n; i++) {
        var a = spin + i / n * 2 * PI + (r() - 0.5) * 0.7, open = depth === 0 ? 0.72 + 0.25 * r() : 0.50 + 0.35 * r();
        var x = unit(M.cross(way, Math.abs(way[1]) > 0.9 ? [1, 0, 0] : [0, 1, 0])), y = M.cross(way, x);
        var next = unit(add(mul(way, Math.cos(open)), add(mul(x, Math.cos(a) * Math.sin(open)), mul(y, Math.sin(a) * Math.sin(open)))));
        next = unit(add(next, [0, 0.10, 0]));
        branch(mix3(mid, to, depth === 0 ? 0.62 + 0.38 * i / n : 0.90), next, long * (depth === 0 ? 0.66 : 0.74) * (0.85 + 0.3 * r()), r0 * (depth === 0 ? 0.50 : 0.60), depth + 1);
      }
    }
    branch([0, 0.34, 0], unit([0.05, 1, 0.02]), 2.15, TRUNK_R, 0);
    for (var i = 0; i < 6; i++) { // its roots
      var a = i / 6 * 2 * PI + 0.3; c.skin(K.tube([[Math.cos(a) * 0.15, 0.95, Math.sin(a) * 0.15], [Math.cos(a) * 0.42, 0.45, Math.sin(a) * 0.42], [Math.cos(a) * 0.95, 0.26, Math.sin(a) * 0.95]], 0.22, 0.05), 420, bark, BARK);
    }
    TIPS = tips;
  }

  function buildLeaves(c) {
    var r = c.rnd, tips = TIPS, mid = [0, 4.2, 0], i;
    for (i = 0; i < 24000; i++) {
      var tip = tips[Math.floor(r() * tips.length)], z = 2 * r() - 1, b = r() * 6.2832, q = Math.sqrt(1 - z * z), d = 0.56 * Math.pow(r(), 0.45);
      var p = [tip[0] + Math.cos(b) * q * d, tip[1] + z * d * 0.8 + 0.05, tip[2] + Math.sin(b) * q * d];
      c.dot(p, unit(add(mul(unit(sub(p, mid)), 0.7), [Math.cos(b) * q, z + 0.25, Math.sin(b) * q])), [0.66 + 0.5 * r(), 0, r()], 1, 0.105, LEAF, 0.15);
    }
  }

  // ---- The record player ----

  function buildDisc(c) {
    var r = c.rnd, VINYL = [0.30, 0.27, 0.42], q, i, n;
    for (q = LABEL + 0.25; q < DISC - 0.1; q += 0.115) {
      n = Math.round(2 * PI * q / 0.105);
      var still = Math.abs(q - 6.1) < 0.1 || Math.abs(q - 8.2) < 0.1 ? 0.4 : 1;
      for (i = 0; i < n; i++) { var a = (i + r() * 0.5) / n * 2 * PI, l = still * (0.75 + 0.5 * r()); c.dot([Math.cos(a) * q, 0, Math.sin(a) * q], null, mul(VINYL, l), 1, 0.115, GROOVE, 0.12); }
    }
    for (i = 0; i < 1500; i++) { a = i / 1500 * 2 * PI; c.dot([Math.cos(a) * DISC, (r() - 0.5) * 0.08, Math.sin(a) * DISC], null, mul(VINYL, 2.4), 1, 0.12, GROOVE, 0.2); }
  }
  /** The label in the middle, with the name on it. */
  function buildLabel(c, o) {
    var r = c.rnd, i, n = 7000, base = mix3(o.glow, o.word, 0.35), UP = [0, 1, 0];
    for (i = 0; i < n; i++) {
      var q = Math.sqrt((i + 0.5) / n) * LABEL, a = i * 2.399963, edge = q > LABEL - 0.16 || Math.abs(q - LABEL + 0.42) < 0.05;
      c.dot([Math.cos(a) * q, 0.02, Math.sin(a) * q], null, edge ? o.pale : base, edge ? 1.0 : 0.26 + 0.12 * r(), 0.07, 0, edge ? 0.3 : 0);
    }
    var spots = K.letters(o.name, 4600, LABEL * 1.56, 1.9, r);
    spots.at.forEach(function (p) { c.dot([p[0], 0.05, -p[1] + 0.1], null, mix3(o.pale, [1, 1, 1], 0.6), 2.4, Math.max(0.045, spots.gap), 0, 0.2); });
    [-2.35, 2.45].forEach(function (z, k) { // hearts over and under it
      for (i = 0; i < 260; i++) { var t = r() * 2 * PI, h = K.HEART(t), f = Math.sqrt(r()) * 0.50; c.dot([h[0] * f, 0.05, z + h[1] * f], null, o.pale, 1.0, 0.05, 0, 0.3); }
    });
  }
  function buildDeck(c) {
    var WOOD = rgb('7A3E1E'), EDGE = rgb('FFC27A'), r = c.rnd, i, a;
    c.block([1.2, DECK - 1.0, -0.6], [28, 2.0, 25], 15000, function (p, n) { if (n[1] > 0.5 && Math.hypot(p[0], p[2]) < 10.5) return null; var g = 0.5 + 0.5 * Math.sin(p[2] * 5 + 1.3 * Math.sin(p[0] * 0.8)); return [WOOD[0], WOOD[1], WOOD[2], (0.34 + 0.4 * g) * (n[1] > 0.5 ? 0.8 : 1)]; });
    c.line([[-12.8, DECK, 11.9], [15.2, DECK, 11.9]], 420, EDGE, 0.55, 0.11, 0.05, 0.3);
    // The platter under the record, with the dots one sets its speed by.
    for (i = 0; i < 3600; i++) { a = i / 3600 * 2 * PI; var y = r(); c.dot([Math.cos(a) * 10.35, -0.12 - y * 0.75, Math.sin(a) * 10.35], [Math.cos(a), 0, Math.sin(a)], rgb('8A7AA0'), 0.5, 0.16); }
    [-3.2, 0].forEach(function (x, k) { // knobs
      c.skin(K.loft([[DECK, 11.6 - k * 0, 8.6 + k * 1.9, 0.7, 0.7], [DECK + 0.45, 11.6, 8.6 + k * 1.9, 0.62, 0.62], [DECK + 0.5, 11.6, 8.6 + k * 1.9, 0.05, 0.05]]), 700, function () { return [EDGE[0], EDGE[1], EDGE[2], 0.8]; });
    });
    // Where the arm stands.
    c.skin(K.loft([[DECK, ARM0[0], ARM0[2], 1.35, 1.35], [DECK + 0.4, ARM0[0], ARM0[2], 1.30, 1.30], [DECK + 0.5, ARM0[0], ARM0[2], 0.55, 0.55], [ARM0[1] - 0.25, ARM0[0], ARM0[2], 0.48, 0.48], [ARM0[1] + 0.35, ARM0[0], ARM0[2], 0.50, 0.50], [ARM0[1] + 0.42, ARM0[0], ARM0[2], 0.05, 0.05]]), 2600, function () { return [0.80, 0.84, 1, 0.75, 0.2]; });
  }
  function buildSpeeds(c) { for (var k = 0; k < 2; k++) for (var i = 0; i < 132; i++) { var a = (i + k * 0.5) / 132 * 2 * PI; c.dot([Math.cos(a) * 10.42, -0.30 - k * 0.32, Math.sin(a) * 10.42], [Math.cos(a), 0, Math.sin(a)], rgb('FFC870'), 1.6, 0.20, 0, 0.3); } }
  /** The arm, lying along +x from its joint. */
  function buildArm(c) {
    var ICE = rgb('BFE3FF'), L = REACH;
    function steel(p, n) { return [ICE[0], ICE[1], ICE[2], 1.15, 0.3]; }
    c.skin(K.tube([[0, 0, 0], [L * 0.55, 0.55, 0.9], [L - 1.2, -0.55, 0.15]], 0.15, 0.12), 3600, steel);
    c.skin(K.loft([[0.45, -1.3, 0, 0.5, 0.5], [0.4, -1.3, 0, 0.52, 0.52], [-0.4, -1.3, 0, 0.52, 0.52], [-0.45, -1.3, 0, 0.05, 0.05]]), 900, steel); // its weight
    c.skin(K.tube([[0, 0, 0], [-0.6, 0, 0], [-1.3, 0, 0]], 0.13, 0.13), 260, steel);
    c.block([L - 0.55, -0.66, 0.05], [1.45, 0.34, 0.62], 1700, function () { return [0.95, 0.97, 1, 1.05, 0.3]; });
    c.line([[L - 0.1, -0.8, 0.05], [L, -1.30, 0.05]], 60, rgb('FFE2A0'), 2, 0.06, 0.02, 0.5);
  }
  function buildRoom(c, o) {
    var r = c.rnd, x, i, colors = [rgb('7A4A8C'), rgb('A04A5C'), rgb('4A5C9C'), rgb('B07A4A'), rgb('4A8C7A'), rgb('8C8CA0')];
    for (x = -21; x < 21; x += 0.34 + 0.16 * r()) { // records on a shelf
      var col = colors[Math.floor(r() * 6)], h = 8.2 + 0.8 * r(), lean = (r() - 0.5) * 0.12;
      for (i = 0; i < 64; i++) { var k = r(); c.dot([x + lean * k, 3.4 + k * h, -19 + 0.1 * r()], null, col, 0.34 * (0.4 + 0.6 * r()), 0.20); }
    }
    for (i = 0; i < 1300; i++) c.dot([-21 + 42 * r(), 3.2 + 0.15 * r(), -18.4], null, rgb('FFB070'), 0.42, 0.16);
    // A lamp to the right, with a globe of light.
    c.skin(K.loft([[DECK, 9.6, -12.4, 1.9, 1.9], [DECK + 0.7, 9.6, -12.4, 1.9, 1.9], [DECK + 0.75, 9.6, -12.4, 0.5, 0.5], [0.6, 9.6, -12.4, 0.35, 0.35]]), 1500, function () { return [0.62, 0.32, 0.16, 0.9]; });
    c.skin(function (u, v) { var a = u * 2 * PI, b = (v - 0.5) * PI; return [9.6 + Math.cos(a) * Math.cos(b) * 2.1, 2.5 + Math.sin(b) * 2.1, -12.4 + Math.sin(a) * Math.cos(b) * 2.1]; }, 3000, function () { return [1, 0.78, 0.46, 1.5]; });
  }
  /** A hundred and one roses in a vase, to the left. */
  function buildRoses(c, tints) {
    var at = [-8.5, 0, -13.2], r = c.rnd, i, j, GREEN = rgb('3E9A4A'), front = unit([9, 17, 40]), side = unit(M.cross([0, 1, 0], front)), top = M.cross(front, side);
    c.skin(K.loft([[DECK, at[0], at[2], 1.1, 1.1], [DECK + 0.6, at[0], at[2], 1.55, 1.55], [1.2, at[0], at[2], 1.75, 1.75], [2.4, at[0], at[2], 1.05, 1.05], [3.0, at[0], at[2], 1.35, 1.35]]), 2600, function (p, n, u, v) { return [0.55, 0.62, 0.95, 0.55 + (Math.abs(v - 0.86) < 0.04 ? 0.8 : 0), 0.2]; });
    for (i = 0; i < 101; i++) {
      var z = 1 - (i + 0.5) / 101 * 1.12, a = i * 2.399963, q = Math.sqrt(Math.max(0, 1 - z * z)), n = [Math.cos(a) * q, z, Math.sin(a) * q], m = add([at[0], 4.7, at[2]], [n[0] * 3.1, n[1] * 2.6, n[2] * 3.1]);
      var x = unit(M.cross(n, [0.1, 0.2, 1])), y = M.cross(n, x), shade = 0.75 + 0.4 * r(), RED = tints[0];
      // Those of the second colour make a heart among the others, turned towards the viewer.
      var hx = M.dot(n, side) / 0.52, hy = M.dot(n, top) / 0.52; if (tints[1] && M.dot(n, front) > 0 && Math.pow(hx * hx + hy * hy - 0.62, 3) - hx * hx * hy * hy * hy < 0) RED = tints[1];
      for (j = 0; j < 62; j++) { var t = Math.sqrt(j / 62), b = j * 2.4, petal = 0.45 + 0.75 * Math.pow(0.5 + 0.5 * Math.sin(b * 1.5 + t * 9), 1.5); c.dot(add(m, add(mul(n, 0.34 * (1 - t * t)), add(mul(x, Math.cos(b) * t * 0.46), mul(y, Math.sin(b) * t * 0.46)))), n, RED, shade * petal * 1.3, 0.115, 0, 0.15); }
      for (j = 0; j < 7; j++) c.dot(add(m, add(mul(n, -0.25), [(r() - 0.5) * 1.2, (r() - 0.5) * 0.6, (r() - 0.5) * 1.2])), n, GREEN, 0.7, 0.12);
    }
  }

  // ---- The two of them ----

  // Children have large heads.
  var LARGER = new Float32Array([1.36, 0, 0, 0, 0, 1.36, 0, 0, 0, 0, 1.36, 0, 0, 0, 0, 1]);

  /** Sitting side by side and leaning back: he has an arm around her, her head is on his shoulder. */
  function poseSitting(t) {
    var breath = 0.005 * Math.sin(t * 1.7), lean = 0.02 * Math.sin(t * 0.6);
    function still(at, to, back, bend) { return { rest: [0, 0, 0], at: at, to: to, back: back, bend: bend, mix: 1 }; }
    return [K.pose({
      hips: [0, 0.14 + breath, 0], lean: -0.22, neck: 0.60, long: [0.28, 0.25], shoulder: [0.425, 0.183], tilt: 0.16 + lean, nod: 0.12,
      hands: [still([-0.02, 0.40, 0.46], [0.3, -0.6, 0.7], [-1, 0, 0.3], [-0.8, -0.3, 0.3]), still([0.42, 0.46, -0.16], [1, -0.4, 0.1], [0, 1, 0], [-0.3, -0.6, -0.9])],
      feet: [{ at: [0.52, 0.085, 0.10], bend: [0.1, 1, 0], turn: 0 }, { at: [0.46, 0.085, -0.11], bend: [0.1, 1, 0], turn: 0 }]
    }), K.pose({
      hips: [0.02, 0.20 + breath, 0], lean: -0.20, neck: 0.575, long: [0.255, 0.235], shoulder: [0.405, 0.132], tilt: -0.50 + lean, nod: 0.05, sway: lean,
      hands: [still([0.34, 0.30, 0.14], [1, -0.2, -0.2], [0, 1, 0], [-0.3, -0.6, 0.9]), still([0.34, 0.32, -0.16], [1, -0.2, -0.1], [0, 1, 0], [-0.3, -0.6, -0.6])]
    })];
  }

  // ---- The scene ----

  function Seasons(options) { Scene.call(this, options); this.turned = 0; }
  Seasons.prototype = Object.create(Scene.prototype);

  Seasons.prototype.steps = function* () {
    var gl = this.gl, me = this, o = this.options, c, i, r = Random(21);
    this.half = gl.getExtension('EXT_color_buffer_float') || gl.getExtension('EXT_color_buffer_half_float');
    gl.getExtension('OES_texture_float_linear');
    var P = { year: [VS_YEAR, G.FS_DUST], yearSolid: [VS_YEAR, G.FS_SOLID], dust: [G.VS_DUST, G.FS_DUST], solid: [G.VS_DUST, G.FS_SOLID], snow: [G.VS_SNOW, G.FS_DUST], number: [G.VS_NUMBER, G.FS_DUST], glow: [G.VS_GLOW, G.FS_GLOW], sky: [G.VS_FLAT, G.FS_SKY], veil: [G.VS_FLAT, G.FS_VEIL], blur: [G.VS_FLAT, G.FS_BLUR], show: [G.VS_FLAT, G.FS_SHOW] };
    Object.keys(P).forEach(function (k) { me[k] = me.program(P[k][0], P[k][1]); });
    this.quad = this.load(new Float32Array([-0.5, -0.5, 0.5, -0.5, -0.5, 0.5, 0.5, 0.5]), [2]);
    function make(seed, build, more) { var c = new Cloud(seed); build(c, more); return me.cloud(c); }
    this.disc = make(1, buildDisc); yield;
    this.label = make(2, buildLabel, o); yield;
    this.deck = make(3, buildDeck); yield;
    this.speeds = make(4, buildSpeeds); this.arm = make(5, buildArm); yield;
    this.wall = make(6, buildRoom, o); yield;
    if (o.roses) { this.roses = make(7, buildRoses, o.roses); yield; }
    var flakes = new Float32Array(3000 * 4);
    for (i = 0; i < flakes.length; i++) flakes[i] = r();
    this.flakes = this.load(flakes, [4]);
    for (var wait = this.compiled(); !wait.next().done;) yield;
    this.covered = true; yield;
    this.tree = make(8, buildTree); yield;
    this.leaves = make(12, buildLeaves); yield;
    this.land = make(9, buildLand); yield;
    this.man = make(10, K.buildMan); yield;
    this.girl = make(11, K.buildGirl); yield;
    for (i = 0; i < 5; i++) { this.draw([0.5, 4, 8, 19, 26][i], 0, true); yield; } // so that the graphics card loads it all now
    this.ready = true;
  };

  // Time; what it looks at; yaw, pitch; what has to fit in, in width and height; how far up the picture is moved.
  var VIEWS = [
    [0, 0.5, 0.2, -0.8, 0.00, 0.72, 23.5, 27, 0.10],
    [TOUCH, 1.2, 0.2, -0.6, 0.06, 0.60, 20.5, 23, 0.08],
    [GROWN, 0.4, 2.2, -0.6, -0.10, 0.42, 17.6, 15.0, 0.06],
    [CHORUS, 0.4, 2.4, -0.5, 0.08, 0.36, 16.6, 14, 0.06],
    [20, 0.3, 2.3, -0.4, -0.08, 0.40, 15.6, 13.4, 0.06],
    [30, 0.4, 2.3, -0.5, -0.06, 0.37, 17, 14.4, 0.06]
  ];
  Seasons.prototype.look = function (t, time, aspect) {
    var tall = aspect < 1 ? 0.40 : 0.36, wide = tall * aspect, when = VIEWS.map(function (v) { return v[0]; }), me = this;
    if (this.pathFor !== aspect) {
      this.path = [1, 2, 3, 4, 5, 6, 8].map(function (k) { return K.curve(when, VIEWS.map(function (v) { return k === 6 ? Math.log(Math.max(v[6] / 2 / wide, v[7] / 2 / tall)) : v[k]; })); });
      this.pathFor = aspect;
    }
    t = Math.min(t, VIEWS[VIEWS.length - 1][0]);
    var p = this.path.map(function (f) { return f(t); }), yaw = p[3] + 0.05 * Math.sin(time * 0.23), pitch = p[4] + 0.015 * Math.sin(time * 0.31), far = Math.exp(p[5]), at = [p[0], p[1], p[2]];
    var f = [-Math.sin(yaw) * Math.cos(pitch), -Math.sin(pitch), -Math.cos(yaw) * Math.cos(pitch)], eye = sub(at, mul(f, far)), r = [Math.cos(yaw), 0, -Math.sin(yaw)], u = M.cross(r, f);
    var view = new Float32Array([r[0], u[0], -f[0], 0, r[1], u[1], -f[1], 0, r[2], u[2], -f[2], 0, -M.dot(r, eye), -M.dot(u, eye), M.dot(f, eye), 1]), n = far * 0.05, z = 300, shift = this.shift = p[6] + this.raise;
    this.view = times(new Float32Array([1 / wide, 0, 0, 0, 0, 1 / tall, 0, 0, 0, -shift, (z + n) / (n - z), -1, 0, 0, 2 * z * n / (n - z), 0]), view);
    this.eye = eye; this.right = r; this.up = u; this.to = f; this.far = far; this.tan = [wide, tall]; this.at = at; this.px = this.h / 2 / tall; this.lens = 0.10;
  };

  function season(table, s) { var i = Math.floor(s), k = s < 1 ? 1 : smooth(s - i, 0, 0.25); return mix3(table[(i + 3) % 4], table[i % 4], k); }

  Seasons.prototype.draw = function (t, time, unseen) {
    var gl = this.gl, canvas = this.canvas, dpr = Math.min(window.devicePixelRatio || 1, 2) * this.fine, o = this.options, a, i, me = this;
    var w = Math.max(2, Math.round((canvas.clientWidth || 390) * dpr)), h = Math.max(2, Math.round((canvas.clientHeight || 780) * dpr));
    if (unseen) { w = 64; h = 128; }
    if (canvas.width !== w || canvas.height !== h) { canvas.width = w; canvas.height = h; }
    this.room(w, h);
    this.time = time; this.least = Math.max(1.6, 1.15 * Math.min(w / 390, h / 780));
    var T = Math.max(0, t), mood = this.mood || {};
    this.raise = mood.raise || 0;
    this.look(T, time, w / h);

    var year = Math.max(0, (T - YEAR0) / LONG), grow = smooth(T, TOUCH + 0.3, GROWN), land = T > TOUCH + 0.3, spin = -this.turned;
    var s4 = year % 4, now = Math.floor(s4), k = year < 1 ? 1 : smooth(s4 - now, 0, 0.3), air = mul(season(AIR, year), grow), calm = mix(1, 0.62, grow);
    function amount(i) { return grow * (now === i ? k : (now + 3) % 4 === i && year >= 1 ? 1 - k : 0); }
    var discM = times(move([0, 0, 0]), turnY(spin)), landM = turnY(0.10 * Math.sin(time * 0.35)), model = function (a, m) { gl.uniformMatrix4fv(a.uModel, false, m); };
    // The arm swings over the record, then comes down.
    var over = smooth(T, 0.15, 1.15), low = smooth(T, 1.1, TOUCH), drift = 0.010 * Math.min(30, T);
    var bear = mix(PI / 2 + 0.06, PI / 2 + 0.37 + drift * 0.10, over), dip = mix(0.045 + 0.06 * Math.sin(PI * Math.min(1, over * 1.1)), -0.004 + 0.002 * Math.sin(time * 9), low);
    var armM = chain(move(ARM0), turnY(-bear), turnZ(dip)), tip = put(armM, [REACH, -1.30, 0.05]);

    gl.bindFramebuffer(gl.FRAMEBUFFER, this.pictures[0].f); gl.viewport(0, 0, w, h);
    gl.disable(gl.BLEND); gl.disable(gl.DEPTH_TEST); gl.depthMask(true); gl.clear(gl.DEPTH_BUFFER_BIT);
    a = this.use(this.sky);
    gl.uniform3fv(a.uTo, this.to); gl.uniform2fv(a.uTan, this.tan); gl.uniform1f(a.uShift, this.shift); gl.uniform1f(a.uOpen, 0);
    gl.uniform3fv(a.uTop, add(mul(o.dark, 0.30), add([0.006, 0.004, 0.016], mul(air, 0.35)))); gl.uniform3fv(a.uLow, add(mul(o.deep, mix(0.16, 0.08, grow)), air)); gl.uniform3f(a.uGround, 0, 0, 0); gl.uniform3f(a.uWarm, 0, 0, 0); gl.uniform1f(a.uMidY, 0.12);
    gl.bindVertexArray(this.quad.vao); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);

    var WARM = [[0.65, 0.62, 0.30], [0.85, 0.62, 0.42], [0.22, 0.18, 0.26], [0.45, 0.32, 0.30]], sun = unit([0.55, 0.75, 0.42]), key = season(KEY, year), fill = season(SKY, year);
    var both = null;
    if (land) {
      var S = 1.25 * smooth(grow, 0.55, 1), seat = chain(landM, move([0.50, 0.42, 0.34]), turnY(-0.42), new Float32Array([S, 0, 0, 0, 0, S, 0, 0, 0, 0, S, 0, 0, 0, 0, 1]));
      if (S > 0.02) both = poseSitting(time).map(function (bones, k) {
        var at = times(seat, move([0, 0, k ? 0.20 : -0.20]));
        // Her skirt lies around her.
        return bones.map(function (m, i) { if (i === K.SKULL) m = times(m, LARGER); return times(at, k && i === K.LOOSE ? chain(m, move([0.16, -0.02, 0]), new Float32Array([1.15, 0, 0, 0, 0, 0.26, 0, 0, 0, 0, 0.95, 0, 0, 0, 0, 1])) : m); });
      });
    }
    function still(a) {
      me.light(a, WARM[0], WARM[1], WARM[2], WARM[3]);
      me.paint(a, me.deck, { show: calm, air: 0.6 }); me.paint(a, me.roses, { show: calm, air: 0.5 }); me.paint(a, me.arm, { model: armM, air: 0.35 });
    }
    function people(a) { if (!both) return; me.light(a, sun, key, add(mul(fill, 2.2), [0.25, 0.20, 0.16]), mul(key, 1.3)); me.paint(a, me.man, { bones: both[0], air: 0.35 }); me.paint(a, me.girl, { bones: both[1], air: 0.35 }); }
    function nature(a) {
      if (!land) return;
      gl.uniform3fv(a.uPal, PAL); gl.uniform1f(a.uYear, year); gl.uniform1f(a.uGrow, grow); gl.uniform1f(a.uPulse, 0);
      me.light(a, sun, key, fill, mul(key, 0.35)); model(a, landM);
      me.paint(a, me.land, {}); me.paint(a, me.tree, {});
      if (a === me.yearSolid.at) gl.depthMask(false); // one sees through the leaves
      me.paint(a, me.leaves, {});
      if (a === me.yearSolid.at) gl.depthMask(true);
    }

    gl.enable(gl.DEPTH_TEST); gl.depthFunc(gl.LEQUAL); gl.enable(gl.BLEND); gl.blendFunc(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA);
    a = this.use(this.yearSolid); gl.uniform1f(a.uSolid, 1); nature(a);
    a = this.use(this.solid); gl.uniform1f(a.uSolid, 1); still(a); people(a);

    gl.blendFunc(gl.ONE, gl.ONE); gl.depthMask(false);
    a = this.use(this.dust); gl.uniform1f(a.uSolid, 0);
    this.paint(a, this.wall, { show: 0.8 * calm });
    still(a);
    this.paint(a, this.label, { model: discM, show: (1 - smooth(grow, 0, 0.25)) * (t < 0 ? 0.95 + 0.25 * Math.sin(time * 2.6) : 1 + smooth(T, 0, 0.3)) });
    this.light(a, [0.2, 0.3, 1], [1, 1, 1], [0.2, 0.2, 0.2], [0, 0, 0]); this.paint(a, this.speeds, { model: discM });
    people(a);
    a = this.use(this.year); gl.uniform1f(a.uSolid, 0); gl.uniform3fv(a.uSheen, [0.50, 0.866, 0]);
    nature(a);
    gl.uniform3fv(a.uPal, PAL); gl.uniform1f(a.uYear, 0); gl.uniform1f(a.uGrow, 1); gl.uniform1f(a.uPulse, T > TOUCH ? 0.2 + (T - TOUCH) * 6.5 : 0); model(a, discM);
    this.paint(a, this.disc, {});

    this.shine([9.6, 2.5, -12.4], 7.5, [1, 0.66, 0.32], 0.85 * calm);
    var spark = bell(T - TOUCH, 0.35);
    this.shine(tip, 1.0 + 3 * spark, [1, 0.80, 0.50], (T > TOUCH ? 0.5 + 0.15 * Math.sin(time * 7) : 0.12) + 2.2 * spark, 1);
    if (land) this.shine([0, 4.4, 0], 9, season([[1, 0.45, 0.65], [0.55, 0.80, 0.25], [1, 0.45, 0.12], [0.45, 0.65, 1]], year), 0.13 * grow);

    if (both) this.shine(put(landM, [0.95, 1.0, 0.55]), 2.6, [1, 0.66, 0.36], 0.10 * grow); // so that one finds them at once

    // Petals, fireflies, leaves, snow.
    a = this.use(this.snow); gl.bindVertexArray(this.flakes.vao); gl.uniform4f(a.uBall, 0, 2.5, 0, 8.6); gl.uniform3f(a.uMid, 0, 4.6, 0); gl.uniform3f(a.uBox, 16, 9, 16);
    [[260, 0.15, [0.35, -0.60, 0.1], [1, 0.60, 0.78], [1, 0.90, 0.95], 1.2], [150, 0.17, [0.1, 0.12, 0.1], [1, 0.85, 0.30], [0.80, 1, 0.35], 1.8], [260, 0.18, [0.6, -0.85, 0.2], [1, 0.45, 0.08], [1, 0.78, 0.15], 1.1], [2900, 0.15, [0.30, -1.15, 0.15], [1, 1, 1], [0.78, 0.90, 1], 1.5]].forEach(function (f, i) {
      var much = amount(i); if (much < 0.01) return;
      gl.uniform1f(a.uSize, f[1]); gl.uniform3fv(a.uWind, f[2]); gl.uniform3fv(a.uC, f[3]); gl.uniform3fv(a.uC2, f[4]); gl.uniform1f(a.uShow, f[5] * much); gl.drawArrays(gl.POINTS, 0, f[0]);
    });
    gl.disable(gl.DEPTH_TEST);
    var dim = this.dim == null ? 1 : this.dim;
    if (dim < 0.995) { a = this.use(this.veil); gl.blendFunc(gl.ZERO, gl.SRC_COLOR); gl.uniform3f(a.uC, dim, dim, dim); gl.bindVertexArray(this.quad.vao); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4); gl.blendFunc(gl.ONE, gl.ONE); }
    this.inFront(w < h ? 0.50 : 0.72, 0.105);
    this.finish(0.07 * spark + (T > CHORUS ? 0.7 * Math.exp(-(T - CHORUS) * 3.4) : 0));
  };

  window.lovePlaces.seasons = {
    Scene: Seasons, parts: PARTS, over: STAY, hold: TOUCH - 0.1, // the needle waits above the record if need be
    rest: function () {}, // one has to be able to read the name
    home: function (me) { me.turned = 0; me.named = false; },
    run: function (me, step, s) {
      me.turned += step * 0.8 * smooth(me.t, 0.1, 1.3);
      // With the chorus the name gathers over the mountains for a while.
      var named = me.t > CHORUS - 0.3 && me.t < PARTS[3] - 0.6;
      if (named !== !!me.named && s.ready) { me.named = named; if (named || !me.mood.text) s.tell(named ? s.options.name : ''); }
    }
  };
})();
