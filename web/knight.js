/* The knight: he looks up to the castle of the princess he loves, sees her marry another, and two
 * tears run from his eyes. He lies down among the poppies, and it rains flowers, which become a
 * name. With "yes" somebody comes to him after all. All of it of tiny particles.
 * It is made with the tools of paris.js, which has to be loaded first.
 */
(function () {
  'use strict';
  var K = window.loveKit, M = K.math, G = K.shaders, Scene = K.Scene, Cloud = K.Cloud, Random = K.Random;
  var clamp = M.clamp, mix = M.mix, smooth = M.smooth, mix3 = M.mix3, add = M.add, mul = M.mul, unit = M.unit, bell = M.bell, rgb = M.rgb;
  var move = M.move, turnX = M.turnX, turnY = M.turnY, turnZ = M.turnZ, chain = M.chain, times = M.times;
  var PI = Math.PI;

  // ---- When, in seconds after the press ----

  var HALL = 2.9, EYES = 6.1, FIELD = 9.5; // her wedding; his eyes; the poppies
  var CHORUS = 11.8, WAIT = 18.0, STAY = 30; // the song's chorus: flowers and the name; he waits; all has been told
  var YES = 1e5, COMES = 0.9; // far away, as nobody knows when she says it
  var PARTS = [0, HALL, EYES, FIELD, CHORUS, WAIT, YES];

  var APEX = 4, FAR = 170, LARGE = 1.7;
  var HIM = [-0.58, 0, -7.0], RIDER = [-0.95, 0, -8.6], CASTLE = [8, 9, -130], SUN = [70, 21, -300], SUN0 = [-26, 30, -300];
  var GRAINS = 18000;
  var GOLD = [1, 0.66, 0.27], PALE = [1, 0.88, 0.66], STEEL = [0.80, 0.84, 0.95], STONE = [0.72, 0.52, 0.42], RED = [0.95, 0.17, 0.07];

  // ---- The field ----

  var GROUND = 'float ground(vec2 p) { return .10 * sin(p.x * .9 + p.y * .5) + .08 * sin(p.y * 1.1 - p.x * .4) + .35 * (sin(p.x * .11 + 1.) + sin(p.y * .13 + p.x * .05)) * smoothstep(8., 30., -p.y); }';
  function ground(x, z) { return 0.10 * Math.sin(x * 0.9 + z * 0.5) + 0.08 * Math.sin(z * 1.1 - x * 0.4) + 0.35 * (Math.sin(x * 0.11 + 1) + Math.sin(z * 0.13 + x * 0.05)) * smooth(-z, 8, 30); }

  var VS_FIELD = G.HEAD + G.DOT + GROUND + [
    'layout(location=0) in vec4 aP; layout(location=1) in vec3 aO; layout(location=2) in vec3 aC; layout(location=3) in vec2 aR;', // where its flower stands; where in the flower it is
    'uniform mat4 uView; uniform float uTime, uShow, uSolid, uWide, uWind; out vec4 vC;',
    'void main() {',
    '  float d = aP.y; vec2 g = vec2(aP.x * (d * uWide + 1.6), ' + APEX.toFixed(1) + ' - d); vec3 p = vec3(g.x, ground(g), g.y) + aO; vBlur = 0.;',
    '  float gust = sin(uTime * 1.3 + g.x * .5 + g.y * .35) + .5 * sin(uTime * 2.3 + g.x * 1.3 + aP.w * 6.); p.x += aO.y * (.05 * gust + uWind * (.20 + .10 * gust)); p.z += aO.y * .03 * gust;',
    '  gl_Position = uView * vec4(p, 1.);',
    '  if (uSolid > .5) { vC = vec4(mix(vec3(.020, .020, .008), vec3(.075, .020, .010), smoothstep(8., 60., d)), uShow); return; }',
    '  float haze = smoothstep(150., 20., d); vec2 s = dot_(max(uLeast * (.85 + .7 * aR.x), aP.z * uPx / max(gl_Position.w, 1e-3)), gl_Position.w); gl_PointSize = s.x;',
    '  vC = vec4(mix(vec3(.80, .30, .10) * dot(aC, vec3(1.)) * .8, aC, .35 + .65 * haze) * mix(1., .12, smoothstep(8., 34., d)) * .78 * (.75 + .5 * aR.y) * uShow * s.y * smoothstep(.5, 1.6, gl_Position.w), 1.);',
    '}'].join('\n');
  var FS_PLAIN = G.HEAD + 'in vec4 vC; out vec4 o; void main() { o = vC; }';

  /** Flowers of many dots near by, of a few further off, at last of one. */
  function growField(r) {
    var out = [], i, j, q, x;
    function grain(u, d, size, own, o, c) { out.push(u, d, size, own, o[0], o[1], o[2], c[0], c[1], c[2], r(), r()); }
    function flower(d, m) {
      var u = (r() - 0.5) * 2, wide = d * 0.42 + 1.6, x = u * wide, z = APEX - d; // as on a phone
      if (Math.abs(x - HIM[0] - 0.3) < 2.0 && Math.abs(z - HIM[2]) < 0.38) return;
      var R = (0.13 + 0.08 * r()) * (d > 25 ? 1.5 : 1), high = 0.30 + 0.28 * r(), own = r(), turn = r() * 6.28, lean = [(r() - 0.5) * 0.8, -0.25 - 0.75 * r()], tone = 0.65 + 0.5 * r();
      for (j = 0; j < m; j++) {
        var a = r() * 2 * PI, e = Math.sqrt(r()), pet = Math.sin((a + turn) * 2), lob = R * (0.80 + 0.20 * Math.abs(pet)) * e, ox = Math.cos(a) * lob, oz = Math.sin(a) * lob;
        var l = (0.26 + 0.50 * Math.pow(e, 1.3) + 0.42 * bell(e - 0.97, 0.08)) * (1 - 0.6 * bell(pet, 0.16) * (e > 0.25 ? 1 : 0)) * (e < 0.22 ? 0.06 : 1) * tone;
        grain(u, d, R * 1.5 / Math.sqrt(m), own, [ox, high + R * 0.55 * e * e + ox * lean[0] + oz * lean[1], oz], mul([1, 0.13 + 0.26 * Math.pow(e, 5), 0.05 + 0.10 * Math.pow(e, 5)], l * (m > 300 ? 2.1 : 1.1)));
      }
      if (m > 30) for (j = 0; j < 9; j++) { var k = r(); grain(u, d, 0.014, own, [(r() - 0.5) * 0.01, high * k, 0], mul([0.30, 0.46, 0.14], 0.5)); }
    }
    for (i = 0; i < 330; i++) flower(2.4 + 6.8 * Math.pow((i + r()) / 330, 0.72), 360);
    for (i = 0; i < 1700; i++) { q = 9.2 + 16 * Math.pow((i + r()) / 1700, 0.62); flower(q, q < 13 ? 64 : 24); }
    for (i = 0; i < 8000; i++) flower(25 + 60 * Math.pow((i + r()) / 8000, 0.60), 5);
    for (i = 0; i < 16000; i++) { q = 80 + (FAR - 82) * Math.pow(r(), 0.7); grain((r() - 0.5) * 2, q, 0.16, r(), [0, 0.5 * r(), 0], mul(RED, 0.25 + 0.4 * r())); }
    for (i = 0; i < 26000; i++) { q = 1.6 + 40 * Math.pow(r(), 1.9); x = 0.10 + 0.32 * r(); grain((r() - 0.5) * 2, q, 0.010, r(), [(r() - 0.5) * 0.1 * x, x, 0], mul([0.24, 0.34, 0.10], 0.25 + 0.5 * r())); }
    for (i = 0; i < 11000; i++) { q = 9.2 + 5.5 * r(); x = 0.08 + 0.26 * r(); grain((r() - 0.5) * 2, q, 0.011, r(), [(r() - 0.5) * 0.1 * x, x, 0], mul([0.42, 0.40, 0.12], 0.25 + 0.6 * r())); } // the grass he lies in
    return new Float32Array(out);
  }

  // ---- What is far off: the castle, the rocks, the falling water ----

  function buildCastle(c) {
    var r = c.rnd, WALL = [1.0, 0.80, 0.62], ROOF = [0.56, 0.36, 0.30], LIT = [1, 0.84, 0.50], X0 = CASTLE[0], Y0 = CASTLE[1], Z0 = CASTLE[2], i, j;
    function tower(x, z, rad, high, roof, n) {
      c.skin(K.loft([[Y0 - 6, X0 + x, Z0 + z, rad, rad], [Y0 + high * 0.5, X0 + x, Z0 + z, rad * 0.95, rad * 0.95], [Y0 + high * 0.93, X0 + x, Z0 + z, rad * 0.95, rad * 0.95], [Y0 + high * 0.95, X0 + x, Z0 + z, rad * 1.22, rad * 1.22], [Y0 + high, X0 + x, Z0 + z, rad * 1.22, rad * 1.22]]), n, function (p, m, u, v) { return v > 0.97 || Math.abs(v - 0.76) < 0.012 ? [1, 0.9, 0.7, 1.0] : [WALL[0], WALL[1], WALL[2], 0.62 + 0.2 * r()]; });
      c.skin(function (u, v) { var a = u * 2 * PI, w = rad * 1.35 * Math.pow(1 - v, 1.12) + 0.01; return [X0 + x + Math.cos(a) * w, Y0 + high + roof * v, Z0 + z + Math.sin(a) * w]; }, Math.round(n * 0.55), function () { return [ROOF[0], ROOF[1], ROOF[2], 0.8 + 0.4 * r()]; });
      for (i = 0; i < high / 2.8; i++) for (j = 0; j < 7; j++) c.dot([X0 + x + (i % 2 - 0.5) * rad * 0.8 + (r() - 0.5) * 0.18, Y0 + high * (0.25 + 0.65 * r() * 0.02 + 0.62 * i / (high / 2.8)) + (r() - 0.5) * 0.5, Z0 + z + rad * 1.02], null, LIT, 1.7, 0.16, 0, 0.3);
      c.line([[X0 + x, Y0 + high + roof, Z0 + z], [X0 + x, Y0 + high + roof + 1.6, Z0 + z]], 16, GOLD, 1.4, 0.12, 0.02);
    }
    [[0, -4, 2.3, 24, 10, 3600], [-4.6, -2, 1.7, 18.5, 7.5, 2400], [5.0, -2, 1.7, 17.5, 7.5, 2400], [-2.6, 1, 1.1, 20.5, 6, 1700], [2.7, 0.5, 1.1, 19.5, 6, 1700], [-8.4, 0, 2.0, 13, 6.5, 2200], [8.8, 0, 2.0, 12, 6.5, 2200], [-12.2, 2, 1.5, 9, 5, 1500], [12.6, 2, 1.5, 8.4, 5, 1500]].forEach(function (t) { tower.apply(null, t); });
    c.block([X0, Y0 + 0.5, Z0 + 1], [26, 13, 5], 8000, function (p, n) { return [WALL[0], WALL[1], WALL[2], 0.5 + 0.16 * r() + (p[1] > Y0 + 6.3 ? 0.5 : 0)]; });
    for (i = 0; i < 24; i++) c.block([X0 - 12.5 + i * 1.08, Y0 + 7.5, Z0 + 3.4], [0.6, 1, 0.5], 40, function () { return [WALL[0], WALL[1], WALL[2], 0.8]; });
    for (i = 0; i < 42; i++) { var x = X0 - 12 + 24 * r(), y = Y0 + 1 + 4.5 * r(); for (j = 0; j < 7; j++) c.dot([x + (r() - 0.5) * 0.2, y + (r() - 0.5) * 0.55, Z0 + 3.7], null, LIT, 1.7, 0.16, 0, 0.3); }
  }
  function wave(x, s) { return Math.sin(x * 1.0 + s) * 0.5 + Math.sin(x * 2.3 + s * 2) * 0.28 + Math.sin(x * 5.1 + s * 3) * 0.14 + Math.sin(x * 11.3 + s) * 0.08; }
  function buildRocks(c) {
    var r = c.rnd, f = function (u, v) { // the hill under the castle
      var a = u * 2 * PI, q = v * v * 62 + 0.1, y = CASTLE[1] + 3.5 - 14.5 * (1 - Math.exp(-Math.pow(q / 21, 1.5))) + 1.1 * wave(a * 3 + q * 0.14, 1) * smooth(v, 0.2, 0.5);
      return [CASTLE[0] + Math.cos(a) * q * 1.15, y, CASTLE[2] + Math.sin(a) * q * 0.8];
    };
    f.mid = [CASTLE[0], -60, CASTLE[2]];
    c.skin(f, 30000, function (p, n) { var k = 0.5 + 0.5 * wave(p[0] * 0.35 + p[1] * 0.9, 2); return [STONE[0], STONE[1], STONE[2], 0.24 + 0.5 * k]; });
  }
  function buildCliff(c) {
    var r = c.rnd;
    var w = function (u, v) { var x = -40 + 36 * u, top = cliff(x); return [x, top * v - 1, -78 - 5 * v + 2.2 * wave(x * 0.55 + 0.4 * wave(v * 4, 2), 3) + 0.8 * wave(v * 9 + x * 0.3, 5)]; };
    w.mid = [-22, 8, -130];
    c.skin(w, 22000, function (p, n, u, v) { var k = 0.5 + 0.5 * wave(p[0] * 1.1 + 0.6 * wave(p[1] * 0.3, 1), 4); return [STONE[0], STONE[1], STONE[2], (0.14 + 0.62 * k * k) * (v > 0.985 ? 2 : 1)]; });
    for (var i = 0; i < 900; i++) { var x = -40 + 36 * r(); c.dot([x, cliff(x) - 1 + 0.9 * r(), -82.5 + r()], null, [0.36, 0.34, 0.14], 0.22 + 0.25 * r(), 0.3); } // what grows on top of them
  }
  function cliff(x) { return Math.max(0.5, (39 - 0.95 * (x + 40)) * (1 - 0.75 * smooth(x, -10, -4.5)) + 2.4 * wave(x * 0.5, 2)); }

  function buildClouds(c) { // long ones, lit from below by the sun
    var r = c.rnd; for (var j = 0; j < 46; j++) {
      var x = (r() - 0.5) * 420, y = 38 + 150 * Math.pow(r(), 1.3), w = 26 + 50 * r(), h = 1.6 + 3.4 * r(), many = 420, warm = 1 - clamp((y - 38) / 130, 0, 1);
      for (var i = 0; i < many; i++) { var a = (r() + r() + r()) / 1.5 - 1, b = r(); c.dot([x + a * w, y + h * (b * (1 - a * a) + 0.5 * wave(a * 5 + j, j)), -420], null, mix3([0.42, 0.24, 0.24], [1, 0.62, 0.28], warm * (1 - 0.6 * b)), (0.10 + 0.34 * Math.pow(1 - b, 2)) * (0.4 + 0.6 * warm), 1.5 + 2.2 * r()); }
    }
  }

  var VS_FALL = G.HEAD + G.DOT + [
    'layout(location=0) in vec4 aP; layout(location=1) in vec4 aR; uniform mat4 uView; uniform float uTime, uShow; out vec4 vC;', // x, z, height, width of its fall
    'void main() {',
    '  float mist = step(.80, aR.w), t = fract(aR.x + uTime * (.16 + .05 * aR.y)), k = t * t * .55 + t * .45; vec3 p;',
    '  if (mist > .5) { t = fract(aR.x + uTime * .07); p = vec3(aP.x + (aR.y - .5) * 10. * (.4 + t), -.5 + t * 7. * aR.z, aP.y + 2.); }',
    '  else p = vec3(aP.x + (aR.y - .5) * (.45 + 2.2 * (aR.y - .5) * (aR.y - .5) * 4.) * aP.w * (.55 + .9 * k) + .07 * sin(k * 9. + aP.x + aR.y * 6.), aP.z * (1. - k) - .5, aP.y + 1.6 * k + aR.z * .5);',
    '  vec4 q = uView * vec4(p, 1.); vec2 d = dot_(uLeast * (.9 + .8 * aR.z), q.w); gl_PointSize = d.x; gl_Position = q;',
    '  vC = vec4(mix(vec3(1., .86, .74), vec3(.86, .92, 1.), aR.y) * (mist > .5 ? .17 * sin(t * 3.14) : .46 * (.35 + .65 * aR.z) * (.45 + .55 * sin(aR.y * 55. + aP.x)) * smoothstep(0., .04, t) * (1. - .55 * k)) * uShow * d.y, 1.);',
    '}'].join('\n');

  // ---- Falling flowers, every one of many dots ----

  var VS_PETAL = G.HEAD + G.DOT + [
    'layout(location=0) in vec4 aF; layout(location=1) in vec4 aQ; layout(location=2) in vec3 aO; layout(location=3) in vec2 aR;',
    'uniform mat4 uView; uniform vec4 uQuiet; uniform vec3 uMid, uBox; uniform float uTime, uShow, uMany, uFall, uSide; out vec4 vC;',
    'void main() {',
    '  float t = uFall * (.75 + .5 * aF.w); vec3 p = aF.xyz * uBox - vec3(0., t, 0.) + vec3(.5 * sin(uTime * (.9 + aQ.x) + aQ.y * 40.) + uSide * (.6 + .5 * aQ.z), 0., .4 * cos(uTime * (.8 + aQ.y) + aQ.x * 40.));',
    '  p = mod(p - uMid, uBox) - uBox * .5; vec3 h = abs(p) / uBox * 2.; float side = (1. - smoothstep(.82, 1., h.x)) * (1. - smoothstep(.85, 1., h.z)) * (1. - smoothstep(.94, 1., h.y)); p += uMid;',
    '  float a = uTime * (1.2 + 2.2 * aQ.x) + aQ.y * 6.28, b = uTime * (.8 + 1.6 * aQ.z) + aQ.w * 6.28, size = .075 + .11 * aQ.w * aQ.w; vec3 o = aO;',
    '  o.yz = mat2(cos(a), sin(a), -sin(a), cos(a)) * o.yz; o.xy = mat2(cos(b), sin(b), -sin(b), cos(b)) * o.xy; p += o * size;',
    '  vec4 q = uView * vec4(p, 1.); float e = length(aO.xz); vec2 d = dot_(max(size * .20 * uPx / max(q.w, .1), uLeast * .8), q.w); gl_PointSize = d.x; gl_Position = q;',
    '  vec3 c = aQ.z < .88 ? mix(vec3(1., .10, .06), vec3(1., .34, .26), e * e * .7) : mix(vec3(1., .62, .55), vec3(1., .90, .82), e);',
    '  vC = vec4(c * (.35 + .9 * e * e) * (.8 + .4 * aR.x) * side * uShow * step(aF.w * .999, uMany) * d.y * smoothstep(2.4, 4.6, q.w) * .95 * (1. - .8 * uQuiet.w * smoothstep(1.25, .8, abs(q.x / q.w / uQuiet.x)) * smoothstep(1.3, .8, abs((q.y / q.w - uQuiet.y) / uQuiet.z))), 1.); if (aF.w > uMany) gl_Position = vec4(2., 2., 2., 1.);',
    '}'].join('\n');

  // ---- The flowers that tell her name and become a heart ----

  var VS_TELL = G.HEAD + G.DOT + [
    'layout(location=0) in vec3 aP; layout(location=1) in vec3 aB; layout(location=2) in vec4 aR;',
    'uniform mat4 uView, uPlane, uHeart; uniform float uT, uDrop, uYes, uTime, uShow, uSize; out vec4 vC;',
    'float ease(float k) { k = clamp(k, 0., 1.); return k * k * (3. - 2. * k); }',
    'void main() {',
    '  float r = aR.x, s = aR.y, u = aR.z; vec3 p, c; float light, size; vec3 flat_ = vec3((r - .5) * 9., .15 + .5 * u, -11. + 8. * s);',
    '  if (uYes >= 0.) {', // out of the field
    '    float k = clamp((uYes - 1.9 * u) / 2.1, 0., 1.), e = ease(k); vec3 to = (uHeart * vec4(aB, 1.)).xyz; float a = s * 6.2832 + e * 4.;',
    '    p = mix(flat_, to, vec3(e, e * e * .4 + e * .6, e)) + sin(3.1416 * e) * vec3(cos(a), .3, sin(a)) * (.5 + .7 * r);',
    '    c = mix(vec3(1., .16, .10), vec3(1., .62, .50), u * u * .8); light = smoothstep(0., .08, k) * (.5 + .7 * s) * (.75 + .6 * smoothstep(-.3, .9, aB.y - aB.x * .6)); size = uLeast * (1. + 1.4 * r * r);',
    '  } else {', // down from the sky, later down to him
    '    vec3 told = (uPlane * vec4(aP + .012 * sin(uTime * 1.5 + aR.xyz * 50.), 1.)).xyz; float g = ease((uT - 1.1 * u) / 1.5), a = s * 6.28 + g * 5.;',
    '    p = told + (1. - g) * vec3(1.6 * sin(a) + (r - .5) * 2., 5.5 + 4. * r, 1.2 * cos(a));',
    '    float f = clamp((uDrop - 2.6 * s) / 3.4, 0., 1.); p = mix(p, flat_, vec3(f, f * f * .5 + f * .5, f)) + sin(3.1416 * f) * vec3(.7 * sin(uTime * 1.5 + r * 40.), 0., .5 * cos(uTime * 1.2 + u * 40.));',
    '    float wave = pow(max(0., sin(aP.x * 1.0 - aP.y * .4 - uTime * 2.)), 12.) * (1. - f), name = smoothstep(.9, 1., g) * (1. - ease(f * 6.));',
    '    c = mix(vec3(1., .20, .13), vec3(1., .80, .64), .45 + .55 * s * s) + wave * .4 * g; light = smoothstep(0., .15, g) * mix(.8, 2.5, name) * (1. - .75 * ease((f - .7) / .3)); size = mix(uLeast * (1. + 1.1 * r * r), uSize * (.55 + .7 * u * u), name);',
    '  }',
    '  vec4 q = uView * vec4(p, 1.); vec2 d = dot_(size, mix(q.w, uFocus.x, .999)); gl_PointSize = d.x; gl_Position = q;',
    '  vC = vec4(c * light * (.85 + .15 * sin(uTime * (1. + 3. * r) + s * 50.)) * uShow * d.y * 1.2, 1.);',
    '}'].join('\n');

  // ---- His eyes ----

  // What is to be seen at a place of the picture: a helmet, its slit, and in it nothing but the eyes.
  // u to the right, v downwards, both from the middle; a grain takes the light of its place.
  var VS_EYES = G.HEAD + G.DOT + [
    'layout(location=0) in vec2 aP; layout(location=1) in vec4 aR;',
    'uniform mat4 uView; uniform float uTime, uShow, uSize; uniform vec4 uTear, uLook; out vec4 vC;', // how far either tear has come and how large it is; gaze, how wide open, how wet
    'float sq(float x) { return x * x; } float qu(float x) { return sq(sq(x)); }',
    'float b_(float x, float w) { x /= w; return exp(-x * x); }',
    'float n_(vec2 p) { return .5 * sin(p.x + 1.7 * sin(p.y * .7)) + .3 * sin(p.x * 2.3 - p.y * 1.9) + .2 * sin(p.x * 5.1 + p.y * 4.3); }',
    'void tear(inout vec3 c, vec2 p, float from, float at, float y0, float big) {',
    '  float path = from + .010 * sin(p.y * 17. + from * 9.), x = p.x - path, t = (p.y - at) / (.062 * big);',
    '  float way = b_(x, .010) * smoothstep(y0 - .012, y0 + .01, p.y) * step(p.y, at); c += vec3(1., .84, .66) * way * (.40 + .9 * b_(x + .004, .0035)) * step(.01, big);',
    '  float w = .034 * big * (t < 0. ? pow(clamp(1. + t / 1.25, 0., 1.), .9) : sqrt(clamp(1. - t * t / .62, 0., 1.))) + 1e-4, e = clamp(abs(x) / w, 0., 1.);',
    '  if (abs(x) < w && big > .02) { c = c * .25 + vec3(1., .93, .84) * (.38 + 1.9 * e * e * e * e + .9 * smoothstep(.1, .8, t)); }',
    '  c += vec3(1., .97, .9) * 9. * step(.3, big) * exp(-sq((x + .012 * big) / .007) - sq((p.y - at + .003) / .014));',
    '}',
    'void main() {',
    '  vec2 p = aP; float u = p.x, v = p.y, hl = sqrt(clamp(1. - u * u / 1.35, 0., 1.));',
    '  float up = -.30 + .035 * cos(u * 2.2), low = .30 - .10 * b_(u, .16) + .07 * abs(u), slit = smoothstep(up, up + .012, v) * (1. - smoothstep(low, low + .012, v)) * step(abs(u), .95);',
    '  float glow = .9 + .1 * sin(uTime * 2.1) + .05 * sin(uTime * 7.3);', // candlelight on the metal
    '  float ham = .86 + .14 * n_(vec2(u * 18., v * 8.)) * n_(vec2(v * 21., u * 5.)) * 2., steel = (1. - slit) * hl * (.13 + .55 * b_(u + .55 + .03 * sin(uTime * .5), .30) * glow + .30 * b_(u - .62, .16)) * ham;',
    '  steel += (b_(v - up + .010, .011) + 1.1 * b_(v - low - .010, .012)) * hl * (.20 + .34 * b_(u + .3, .5)) * step(abs(u), .97);',
    '  steel += b_(u, .030) * (1. - slit) * .55 * hl + (b_(v + .62, .014) + b_(v - 1.02, .014)) * .30 * hl;',
    '  float bx = (fract((u + .975) / .15) - .5) * .15; steel += .9 * b_(bx, .016) * b_(v + .68, .016) * hl;',
    '  vec2 hole = vec2(abs(u) - .38, mod(v - .62 + .065, .13) - .065); hole.x = mod(hole.x + .07, .14) - .07; if (abs(abs(u) - .38) < .2 && v > .56 && v < .95) steel *= 1. - .95 * exp(-sq(hole.x * hole.x / .0004 + hole.y * hole.y / .0016));',
    '  vec3 c = steel * vec3(1., .62, .24);',
    '  if (slit > .0) {',
    '    float face = .20 + .30 * b_(u + .22, .34) * b_(v - .17, .16) + .24 * b_(u - .40, .22) * b_(v - .19, .10) - .12 * b_(abs(u) - .17, .07) * b_(v + .02, .09);',
    '    face += .30 * b_(u + .035, .040) * smoothstep(-.14, .10, v) - .10 * b_(u - .065, .05); vec3 eye = vec3(0.); float cover = 0., cry = uLook.w;',
    '    float s = u < 0. ? -1. : 1., ex = s * .43, ey = .035, q = (u - ex) / .205, w = q * s, aq = abs(q);',
    '    float bot = ey + .060 * pow(clamp(1. - pow(aq, 2.2), 0., 1.), .8) + .018 * w, top = ey - .080 * pow(clamp(1. - pow(abs(q + .05 * s), 2.1), 0., 1.), .75) + .018 * w, lid = mix(bot - .004, top, uLook.z);',
    '    if (v > lid && v < bot && aq < 1.) {',
    '      cover = 1.; vec2 i = vec2(u - ex + .010 - uLook.x, v - ey + .004 - uLook.y); float d = length(i), a = atan(i.y, i.x);',
    '      eye = .30 * (1. - .60 * aq * aq) * (.25 + .75 * smoothstep(lid, lid + .070, v)) * mix(vec3(1., .74, .58), vec3(1., .56, .44), cry * .6 * aq);',
    '      if (d < .083) { float ray = .55 + .45 * n_(vec2(a * 9., 5.)); eye = vec3(.62, .34, .12) * ray * (.35 + 1.1 * d * d / .0069) * step(d, .076) * (.55 + .9 * smoothstep(-.03, .06, i.y)); }',
    '      eye *= 1. - .98 * step(d, .032); eye += vec3(1., .88, .66) * (3.2 * b_(length(i - vec2(-.026, -.028)), .0125) + 1.6 * b_(length(i - vec2(.024, .024 + .003 * sin(uTime * 5.))), .008));',
    '      eye += vec3(1., .88, .66) * (.35 + .9 * cry) * b_(v - bot + .006 + .004 * cry, .006 + .004 * cry) * step(aq, .92);',
    '    }',
    '    face += .24 * b_(v - lid + .030, .011) * step(aq, 1.02) + .28 * b_(v - bot - .050, .018) * exp(-qu(aq / .9));',
    '    face *= (1. - .92 * b_(v - lid + .005, .010) * step(aq, 1.04)) * (1. - .55 * b_(v - bot - .004, .007) * step(aq, 1.));',
    '    float brow = -.118 - .018 * clamp(1. - sq((w - .2) / 1.1), 0., 1.) - (.055 + .012 * cry) * clamp(.1 - w, 0., 1.2) + .045 * clamp(w, 0., 1.2), hair = exp(-qu((v - brow) / (.032 - .011 * clamp(w, -1., 1.2)))) * smoothstep(-1.15, -.72, w) * smoothstep(1.25, .8, w);',
    '    face *= 1. - .95 * hair * (.80 + .20 * step(-.5, n_(vec2(u * 180., v * 160. * s))));',
    '    float shade = smoothstep(up, up + .10, v) * (.55 + .45 * smoothstep(up, up + .25, v));',
    '    vec3 f = face * (1. - cover) * shade * vec3(1., .56, .34) * 1.05 + eye * max(shade, .55) * 1.25; tear(f, p, -.40, uTear.x, .092, uTear.y); tear(f, p, .46, uTear.z, .092, uTear.w); c = mix(c, f, slit);',
    '  }',
    '  vec3 at = vec3(u, -v, (slit > .5 ? -.10 + .05 * b_(u + .03, .10) : .32 * hl + .03 * b_(u, .05) - .28)); at.xy += .0025 * (aR.xy - .5);',
    '  vec4 q4 = uView * vec4(at, 1.); vec2 d2 = dot_(uSize * (slit > .5 ? .62 : 1.25) * (.55 + .75 * aR.z * aR.z) * uPx / max(q4.w, .01), mix(q4.w, uFocus.x, .9)); gl_PointSize = d2.x; gl_Position = q4;',
    '  float blink = pow(max(0., sin(uTime * (1. + 2. * aR.x) + aR.y * 90.)), 34.) * (1. - slit);',
    '  vC = vec4(c * (.45 + 1.1 * aR.w) * (1. + 1.6 * blink) * (slit > .5 ? .95 : 2.3) * uShow * d2.y, 1.);',
    '}'].join('\n');

  // ---- He ----

  // Polished steel: the evening sky above, its bright edge, the red field below.
  var VS_STEEL = G.VS_DUST.replace('if (body > .5) c =', [
    'if (body > .5) { vec3 v = reflect(-e, n); float s = max(dot(v, uKey), 0.);',
    '  vec3 env = mix(vec3(.17, .035, .022), uKeyC * .62, smoothstep(-.12, .05, v.y)); env = mix(env, uFill, smoothstep(.07, .36, v.y));',
    '  c = aC * (env * 1.15 + uFill * .22 + uKeyC * (.30 * max(dot(n, uKey), 0.) + .9 * pow(s, 6.) + 6.5 * pow(s, 34.))) * mix(.22, 1.45, smoothstep(-.35, .85, dot(n, uKey))) + uRim * (.25 + aC) * pow(1. - clamp(f, 0., 1.), 3.) * (1. - .8 * uSolid); } else if (body > 2.) c ='].join('\n'));

  var LINE = 0.35;
  function egg(m, s) { var f = function (u, v) { var a = u * 2 * PI, b = (v - 0.5) * PI; return [m[0] + Math.cos(a) * Math.cos(b) * s[0], m[1] + Math.sin(b) * s[1], m[2] + Math.sin(a) * Math.cos(b) * s[2]]; }; f.mid = m; return f; }
  /** In armour, on the same bones as everybody: plates with dark seams and bright edges. */
  function buildKnight(c) {
    var r = c.rnd, skin = c.skin; c.skin = function (f, n, color, bone) { skin.call(c, f, Math.round(n * 2.1), color, bone); };
    c.skin(K.loft([[0.40, 0, 0, 0.165, 0.245], [0.43, 0, 0, 0.170, 0.250], [0.50, -0.004, 0, 0.128, 0.165], [0.57, 0, 0, 0.112, 0.118], [0.63, 0, 0, 0.108, 0.104]]), 1900, function (p) { var k = Math.sin(p[1] * 330) * Math.sin(Math.atan2(p[2], p[0]) * 44); return p[1] < 0.42 ? [GOLD[0], GOLD[1], GOLD[2], 1.3, 0.3] : [STEEL[0], STEEL[1], STEEL[2], 0.35 + 0.6 * smooth(k, -0.3, 0.6)]; }, 0); // mail about his neck
    function steel(k, spark) { return [STEEL[0], STEEL[1], STEEL[2], k * (0.9 + 0.2 * r()), spark || 0.12]; }
    function plates(seams) { return function (p, n, u, v) { for (var i = 0; i < seams.length; i++) { var d = p[1] - seams[i]; if (Math.abs(d) < 0.006) return steel(0.06); if (d > 0 && d < 0.020) return steel(1.7, 0.4); } return steel(0.85); }; }
    c.skin(K.loft([[-0.20, 0, 0, 0.05, 0.05], [-0.19, 0, 0, 0.165, 0.215], [-0.06, 0, 0, 0.140, 0.190], [0.06, 0.002, 0, 0.122, 0.165], [0.17, 0.016, 0, 0.138, 0.172], [0.30, 0.028, 0, 0.158, 0.198], [0.40, 0.012, 0, 0.140, 0.205], [0.465, 0, 0, 0.110, 0.180], [0.52, -0.004, 0, 0.088, 0.110], [0.58, 0, 0, 0.090, 0.095], [0.59, 0, 0, 0.02, 0.02]]), 6500, function (p, n, u, v) {
      if (p[0] > 0 && Math.abs(p[2]) < 0.006 && p[1] > 0.10) return steel(1.9, 0.4); return plates([-0.12, -0.06, 0.0, 0.06, 0.12, 0.47])(p, n, u, v);
    }, 0);
    var head = K.loft([[-0.045, 0.01, 0, 0.03, 0.03], [-0.04, 0.012, 0, 0.100, 0.094], [0.04, 0.020, 0, 0.128, 0.112], [0.12, 0.014, 0, 0.134, 0.118], [0.19, 0.0, 0, 0.122, 0.110], [0.245, -0.008, 0, 0.078, 0.074], [0.265, -0.010, 0, 0.01, 0.01]]), visor = function (u, v) { var p = head(u, v), k = Math.max(0, Math.cos(u * 2 * PI)); p[0] += 0.060 * Math.pow(k, 5) * bell(p[1] - 0.055, 0.075); return p; }; visor.mid = [0, 0.1, 0];
    c.skin(visor, 4600, function (p) { // the helmet
      var y = p[1], z = p[2], x = p[0];
      if (x > 0.03 && Math.abs(y - 0.125) < 0.011) return Math.abs(z) < 0.008 ? steel(1.4) : null; // its slit
      if (x > 0.03 && Math.abs(y - 0.125) < 0.020) return steel(1.9, 0.4);
      if (x > 0.02 && Math.abs(z) < 0.006) return steel(1.9, 0.3);
      if (x > 0.05 && y < 0.085 && y > 0.0 && Math.sin(y * 210) > 0.5 && Math.sin(z * 190 + 1.5) > 0.4) return steel(0.05);
      return Math.abs(x - 0.02) < 0.006 ? steel(0.1) : steel(0.85);
    }, 1);
    [0, 1].forEach(function (s) {
      var b = s * 3, side = s ? -1 : 1;
      c.skin(egg([0, 0.005, side * 0.012], [0.118, 0.098, 0.112]), 900, function (p) { var d = Math.abs(p[1] + 0.030); return d < 0.006 ? steel(0.12) : d < 0.013 ? [GOLD[0], GOLD[1], GOLD[2], 1.3, 0.3] : steel(0.95, 0.2); }, 2 + b); c.skin(egg([0, -0.085, 0], [0.094, 0.050, 0.092]), 380, function (p) { return steel(Math.abs(p[1] + 0.105) < 0.006 ? 0.12 : 0.85, 0.2); }, 2 + b);
      c.skin(K.round(0, 0.076, 0.064, 0.28), 1000, plates([-0.12, -0.20]), 2 + b); c.skin(egg([0, -0.28, 0], [0.066, 0.058, 0.066]), 360, function () { return steel(1.3, 0.3); }, 2 + b);
      c.skin(K.round(0, 0.066, 0.050, 0.215), 800, plates([-0.07, -0.16]), 3 + b); c.skin(K.loft([[-0.14, 0, 0, 0.05, 0.05], [-0.145, 0, 0, 0.064, 0.064], [-0.215, 0, 0, 0.046, 0.046]]), 260, function () { return steel(1.25, 0.2); }, 3 + b); // gauntlet
      c.skin(egg([0, -0.055, 0], [0.030, 0.066, 0.046]), 420, plates([-0.03, -0.055, -0.08]), 4 + b); c.skin(egg([0, -0.035, side * 0.045], [0.018, 0.040, 0.018]), 90, function () { return steel(0.8); }, 4 + b);
      c.skin(K.round(0, 0.100, 0.076, 0.45), 1500, plates([-0.10, -0.34]), 8 + b); c.skin(egg([0.015, -0.45, 0], [0.084, 0.074, 0.080]), 520, function (p) { return steel(Math.abs(p[1] + 0.45) < 0.008 ? 0.2 : 1.35, 0.3); }, 8 + b);
      c.skin(K.loft([[0.05, 0, 0, 0.02, 0.02], [0.03, 0, 0, 0.066, 0.066], [-0.12, -0.006, 0, 0.076, 0.072], [-0.30, 0, 0, 0.060, 0.058], [-0.42, 0, 0, 0.058, 0.056], [-0.425, 0, 0, 0.02, 0.02]]), 1300, plates([-0.06, -0.36]), 9 + b);
      c.skin(function (u, v) { var a = u * 2 * PI, x = mix(-0.08, 0.235, v), e = Math.sqrt(Math.max(0.002, 1 - Math.pow(2 * v - 1, 6))), h = mix(0.062, 0.026, smooth(v, 0.25, 0.95)); return [x, -0.078 + h + Math.sin(a) * h * e, Math.cos(a) * 0.046 * (1 - 0.5 * smooth(v, 0.6, 1)) * e]; }, 620, function (p) { return steel(Math.sin(p[0] * 90) > 0.8 ? 0.15 : 0.95, 0.2); }, 10 + b);
    });
  }
  function buildCape(c) { // worn wool, from his shoulders down
    c.skin(function (u, v) { var a = PI + (u - 0.5) * (2.9 - 0.5 * v), w = 0.155 + 0.20 * v, f = 0.022 * Math.sin(u * 30 + 2 * v) * v; return [Math.cos(a) * (w * 0.95 + f) - 0.05 * v, 0.50 - 1.34 * v, Math.sin(a) * (w + 0.095 + f)]; }, 7500, function (p, n, u, v) { var k = 0.5 + 0.5 * Math.sin(u * 30 + 2 * v + 1); return [0.46, 0.27, 0.13, (0.30 + 0.85 * k) * (v > 0.97 || v < 0.03 ? 1.7 : 1)]; });
  }
  function buildSword(c) { // standing in the earth
    c.skin(K.loft([[0, 0, 0, 0.004, 0.030], [0.1, 0, 0, 0.007, 0.030], [0.88, 0, 0, 0.008, 0.036], [0.89, 0, 0, 0.008, 0.036]]), 1500, function (p) { return [STEEL[0], STEEL[1], STEEL[2], Math.abs(p[2]) < 0.006 ? 0.35 : 1.3, 0.3]; });
    c.skin(K.loft([[0.90, 0, 0, 0.016, 0.016], [1.08, 0, 0, 0.014, 0.014]]), 260, function (p) { return [0.5, 0.28, 0.14, Math.sin(p[1] * 260) > 0 ? 1.2 : 0.4]; });
    c.skin(egg([0, 0.89, 0], [0.018, 0.018, 0.135]), 320, function () { return [1, 0.72, 0.34, 1.3, 0.4]; }); c.skin(egg([0, 1.10, 0], [0.028, 0.028, 0.028]), 160, function () { return [1, 0.72, 0.34, 1.3, 0.4]; });
  }
  function still(at, to, back, bend) { return { rest: [0, 0, 0], at: at, to: to, back: back, bend: bend, mix: 1 }; }
  /** Leaning back in the grass, his hands on his belly, one knee up. */
  function poseLying(t) {
    var breath = 0.010 * Math.sin(t * 1.5);
    return K.pose({
      hips: [0, 0.20, 0], lean: -0.74, neck: 0.60, long: [0.28, 0.25], shoulder: [0.425, 0.200], tilt: 0.06 + 0.02 * Math.sin(t * 0.5), nod: 0.42, look: -0.22,
      hands: [still([0.035, 0.43 + breath, 0.06], [0.5, -0.1, -0.9], [0.4, 0.9, 0], [-0.5, 0.1, 0.9]), still([-0.01, 0.46 + breath, -0.04], [0.5, -0.1, 0.9], [0.4, 0.9, 0], [-0.5, 0.1, -0.9])],
      feet: [{ at: [0.86, 0.12, 0.13], bend: [0.15, 1, 0.1], turn: 0.9 }, { at: [0.50, 0.09, -0.13], bend: [0.1, 1, 0], turn: 0.10 }]
    });
  }
  /** On his horse, a banner in his right hand. */
  function poseRiding(t) {
    var b = 0.006 * Math.sin(t * 1.5);
    return K.pose({
      hips: [-0.05, 1.86 + b, 0], lean: -0.02, neck: 0.60, long: [0.28, 0.25], shoulder: [0.425, 0.200], nod: 0.16, look: 0.35 + 0.08 * Math.sin(t * 0.4), tilt: 0,
      hands: [still([0.40, 2.12 + b, 0.33], [0.3, 0.2, -0.9], [1, 0, 0], [-0.3, -0.8, 0.7]), still([0.42, 2.02 + b, -0.06], [0.9, -0.1, 0.2], [0, 1, 0], [-0.4, -0.8, -0.5])],
      feet: [{ at: [0.16, 1.06, 0.45], bend: [1, 0.2, 0.5], turn: 0.05 }, { at: [0.16, 1.06, -0.45], bend: [1, 0.2, -0.5], turn: 0.05 }]
    });
  }
  function poseStanding(t) {
    var b = 0.005 * Math.sin(t * 1.5);
    return K.pose({
      hips: [0, 0.975 + b, 0], lean: 0.03, neck: 0.60, long: [0.28, 0.25], shoulder: [0.425, 0.200], nod: -0.06 - 0.10 * smooth(t, 4.6, 6), tilt: 0, look: 0.10,
      hands: [still([0.06, 0.76, 0.30], [0.1, -1, 0], [0.2, 0, 1], [-0.6, 0, 0.6]), still([0.06, 0.76, -0.30], [0.1, -1, 0], [0.2, 0, -1], [-0.6, 0, -0.6])],
      feet: [{ at: [0, 0.085, 0.12], bend: [1, 0, 0], turn: 0 }, { at: [0, 0.085, -0.12], bend: [1, 0, 0], turn: 0 }]
    });
  }
  function poseKneeling(t, up) {
    var b = 0.006 * Math.sin(t * 1.5);
    return K.pose({
      hips: [-0.07, 0.535 + b, 0], lean: 0.05, neck: 0.60, long: [0.28, 0.25], shoulder: [0.425, 0.200], nod: 0.30, look: 0, tilt: 0,
      hands: [still([0.20, 0.64, 0.20], [0.9, -0.3, -0.2], [0, 1, 0], [-0.5, -0.5, 0.8]), still([0.47, 0.96 + b, -0.08], [1, 0.15, 0], [0, -1, 0], [-0.2, -1, -0.4])],
      feet: [{ at: [-0.50, 0.135, 0.12], bend: [0.5, -1, 0], turn: -1.15 }, { at: [0.39, 0.085, -0.13], bend: [1, 0.35, 0], turn: 0 }]
    });
  }

  // ---- The others ----

  /** Gives what is red in a cloud (or blue) another colour. */
  function dye(c, what, color) {
    for (var i = 0; i < c.n; i++) { var k = i * 13 + 6, d = c.data, a = d[k], b = d[k + 1], e = d[k + 2], l = Math.max(a, b, e); if (what === 'red' ? a > 2 * b && a > 1.6 * e : e > 1.5 * a) { l *= what === 'red' ? 1.0 : 1.5; d[k] = color[0] * l; d[k + 1] = color[1] * l; d[k + 2] = color[2] * l; } }
  }
  function crown(c) { for (var i = 0; i < 420; i++) { var a = c.rnd() * 2 * PI, h = c.rnd(), top = 0.045 + 0.045 * Math.abs(Math.cos(a * 3)); c.dot([Math.cos(a) * 0.104 - 0.01, 0.215 + h * top, Math.sin(a) * 0.092], [Math.cos(a), 0, Math.sin(a)], [1, 0.78, 0.34], 1.7, 0.010, 1, 0.5); } }
  function buildBride(c) {
    K.buildGirl(c); dye(c, 'red', [1, 0.93, 0.90]); crown(c);
  }
  function buildLove(c) { K.buildGirl(c); dye(c, 'red', [1, 0.90, 0.80]); }
  function buildVeil(c) {
    c.skin(function (u, v) { var a = PI + (u - 0.5) * 2.5, w = 0.115 + 0.38 * v * v; return [Math.cos(a) * w - 0.45 * v * v, 0.20 - 1.62 * v, Math.sin(a) * w * 1.1]; }, 3600, function (p, n, u, v) { var k = 0.5 + 0.5 * Math.sin(u * 50); return [1, 0.97, 0.95, 0.42 + 0.55 * k + (v > 0.97 || u < 0.02 || u > 0.98 ? 0.6 : 0)]; }); // her veil
  }
  function buildPrince(c) {
    K.buildMan(c); dye(c, 'blue', [0.62, 0.10, 0.14]); crown(c);
    c.skin(function (u, v) { var a = PI + (u - 0.5) * 2.7, w = 0.15 + 0.17 * v; return [Math.cos(a) * w * 0.9 - 0.05 * v, 0.47 - 1.28 * v, Math.sin(a) * (w + 0.05)]; }, 5200, function (p, n, u, v) { var k = 0.5 + 0.5 * Math.sin(u * 42); return v > 0.95 || v < 0.05 ? [1, 0.9, 0.78, 1] : [0.85, 0.08, 0.13, 0.45 + 0.75 * k]; }, 0); // his cloak
  }
  /** A body along a line: x, y, how deep and how wide it is there; `z` to one side. */
  function sweep(P, z) {
    var n = P.length - 1;
    function at(v, k) { v = clamp(v, 0, 1); var i = Math.min(n - 1, Math.floor(v * n)), t = v * n - i, a = P[Math.max(0, i - 1)][k], b = P[i][k], c = P[i + 1][k], d = P[Math.min(n, i + 2)][k]; return b + 0.5 * t * (c - a + t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a))); }
    function point(u, v) { var a = u * 2 * PI, x = at(v + 0.01, 0) - at(v - 0.01, 0), y = at(v + 0.01, 1) - at(v - 0.01, 1), l = Math.hypot(x, y) || 1, deep = Math.cos(a) * Math.max(0.001, at(v, 2)); return [at(v, 0) - y / l * deep, at(v, 1) + x / l * deep, (z || 0) + Math.sin(a) * Math.max(0.001, at(v, 3))]; }
    return point;
  }
  function buildHorse(c) { // a bay one: dark legs, mane and tail
    var r = c.rnd, i, k, COAT = [0.47, 0.30, 0.18], DARK = [0.17, 0.10, 0.07];
    function bay(low) { return function (p) { var d = smooth(p[1], 0.95, 0.62) * (low ? 1 : 0), q = mix3(COAT, DARK, d); return [q[0], q[1], q[2], 0.85 + 0.3 * r()]; }; }
    c.skin(sweep([[-0.93, 1.50, 0.03, 0.03], [-0.86, 1.46, 0.23, 0.16], [-0.68, 1.42, 0.335, 0.265], [-0.40, 1.41, 0.330, 0.285], [-0.05, 1.37, 0.325, 0.290], [0.25, 1.36, 0.345, 0.275], [0.48, 1.39, 0.355, 0.250], [0.66, 1.43, 0.26, 0.175], [0.75, 1.46, 0.04, 0.04]]), 6500, function (p) {
      var w = p[0] + 0.06, edge = Math.abs(w) > 0.29 || p[1] < 1.17; // his saddlecloth
      if (Math.abs(w) < 0.32 && p[1] > 1.13) return edge ? [1, 0.70, 0.30, 1.0, 0.2] : [0.50, 0.050, 0.055, 0.8 + 0.3 * r()]; return bay(false)(p);
    });
    c.skin(sweep([[0.44, 1.48, 0.34, 0.20], [0.66, 1.71, 0.255, 0.145], [0.83, 1.96, 0.180, 0.100], [0.95, 2.17, 0.140, 0.082], [1.02, 2.28, 0.09, 0.055]]), 2600, bay(false));
    c.skin(sweep([[0.98, 2.31, 0.02, 0.02], [1.04, 2.26, 0.125, 0.080], [1.16, 2.14, 0.122, 0.078], [1.29, 1.98, 0.082, 0.058], [1.39, 1.86, 0.068, 0.052], [1.45, 1.79, 0.052, 0.044], [1.48, 1.755, 0.01, 0.01]]), 2000, function (p) { var l = Math.abs((p[0] - 1.24) * 0.77 - (p[1] - 2.04) * 0.64); if (l < 0.010 || Math.abs(p[0] - 1.05) < 0.010) return [0.9, 0.62, 0.28, 0.9, 0.2]; var q = mix3(COAT, DARK, smooth(p[0], 1.30, 1.46)); return [q[0], q[1], q[2], 0.95]; }); // with its bridle
    [1, -1].forEach(function (s) { c.skin(sweep([[0.99, 2.33, 0.030, 0.022], [1.00, 2.40, 0.034, 0.020], [1.03, 2.49, 0.004, 0.004]], s * 0.055), 130, bay(false)); });
    var FORE = [[0.50, 1.36, 0.16, 0.09], [0.52, 1.08, 0.098, 0.078], [0.53, 0.88, 0.064, 0.052], [0.540, 0.79, 0.064, 0.056], [0.535, 0.70, 0.045, 0.040], [0.530, 0.42, 0.036, 0.032], [0.540, 0.25, 0.047, 0.042], [0.575, 0.14, 0.036, 0.036], [0.600, 0.09, 0.058, 0.050], [0.615, 0.01, 0.072, 0.062]];
    var HIND = [[-0.64, 1.36, 0.25, 0.14], [-0.61, 1.13, 0.170, 0.110], [-0.67, 0.93, 0.096, 0.074], [-0.765, 0.77, 0.068, 0.050], [-0.770, 0.67, 0.052, 0.044], [-0.745, 0.42, 0.041, 0.036], [-0.725, 0.26, 0.050, 0.043], [-0.685, 0.14, 0.038, 0.038], [-0.660, 0.09, 0.060, 0.052], [-0.645, 0.01, 0.074, 0.062]];
    function leg(P, z, far) { c.skin(sweep(P.map(function (p, i) { return [p[0] + far * smooth(i, 1, 6), p[1], p[2], p[3]]; }), z), 1250, bay(true)); }
    leg(FORE, 0.155, 0.02); leg(FORE, -0.155, 0.20); leg(HIND, 0.165, -0.06); leg(HIND, -0.165, 0.16);
    for (i = 0; i < 2600; i++) { k = r(); var fall = r(), s = r() < 0.7 ? 1 : -1; c.dot([mix(0.50, 0.96, k) - 0.16 * (1 - 0.3 * k) - 0.05 * fall + 0.02 * Math.sin(k * 40), mix(1.78, 2.36, Math.pow(k, 0.9)) - 0.26 * fall * fall, s * (0.02 + 0.13 * Math.sqrt(fall) * (1.25 - 0.5 * k)) + 0.01 * (r() - 0.5)], null, mix3([0.30, 0.18, 0.11], COAT, 0.5 * r()), 0.9 * (0.4 + 0.8 * Math.pow(Math.sin(k * 60 + fall * 2), 2)), 0.018); } // mane
    c.skin(sweep([[-0.84, 1.62, 0.03, 0.03], [-0.98, 1.58, 0.050, 0.046], [-1.08, 1.34, 0.078, 0.070], [-1.10, 1.00, 0.092, 0.080], [-1.06, 0.66, 0.070, 0.060], [-1.03, 0.42, 0.012, 0.012]]), 1700, function (p, n, u, v) { var l = 0.5 + 0.5 * Math.sin(u * 50 + v * 5); return [DARK[0] * 1.5, DARK[1] * 1.5, DARK[2] * 1.5, (0.5 + 1.1 * l) * (v > 0.8 && r() < 0.5 ? 0.3 : 1)]; }); // tail
    c.skin(egg([-0.06, 1.74, 0], [0.27, 0.055, 0.17]), 700, function (p) { return Math.abs(p[0] + 0.06) > 0.2 ? [0.9, 0.6, 0.27, 0.9] : [0.34, 0.17, 0.08, 1]; }); // saddle
    [1, -1].forEach(function (s) { c.line([[1.30, 1.95, s * 0.06], [1.0, 1.86, s * 0.13], [0.45, 2.02, s * 0.05]], 260, [0.9, 0.62, 0.28], 0.8, 0.012, 0.004); }); // reins
  }
  function buildBanner(c) { // the pole at 0, the cloth towards -x, waving by itself
    c.line([[0, -1.1, 0], [0, 2.35, 0]], 420, GOLD, 0.9, 0.022, 0.012);
    for (var i = 0; i < 2600; i++) { var u = c.rnd(), v = c.rnd(), cut = v < 0.5 ? v : 1 - v; if (u > 0.72 + 0.56 * (0.5 - cut)) continue; c.dot([-u * 1.25, 2.28 - v * 0.62 - 0.05 * u, 0.10 * Math.sin(u * 7) * u], null, mix3([1, 0.10, 0.07], [1, 0.45, 0.20], v < 0.08 || v > 0.92 ? 1 : 0.15 * c.rnd()), 0.55 + 0.45 * Math.sin(u * 7 + 0.8), 0.030, 0, 0.1); }
  }

  // ---- The hall ----

  function gothic(t, half, high) { // a pointed arch, from its left foot to its right one
    var s = t < 0.5 ? -1 : 1, k = t < 0.5 ? t * 2 : 2 - t * 2; if (k < 0.55) return [s * half, k / 0.55 * high * 0.60];
    var a = (k - 0.55) / 0.45 * 1.12; return [s * half * (1 - (1 - Math.cos(a)) / (1 - Math.cos(1.12))), high * (0.60 + 0.40 * Math.sin(a) / Math.sin(1.12))];
  }
  function buildHall(c) {
    var r = c.rnd, i, j, k, a, q;
    for (j = 0; j < 7; j++) { // arches, one behind the other
      var z = 1.5 - j * 3.2, n = 6400 - j * 300; for (i = 0; i < n; i++) { var t = r(), e = (i % 5) / 4 - 0.5, p = gothic(t, 3.5 + e * 0.50, 9.4 + e * 0.6); c.dot([p[0], p[1], z + (r() - 0.5) * 0.25 + e * 0.2], null, mix3(GOLD, PALE, r() * 0.6), (0.30 + 0.5 * Math.abs(e)) * (0.7 + 0.5 * r()), 0.050, 0, 0.1); }
      [1, -1].forEach(function (s) { for (i = 0; i < 260; i++) { a = r() * 2 * PI; c.dot([s * (3.5 + 0.42 * Math.cos(a)), 5.62 + (r() - 0.5) * 0.18, z + 0.42 * Math.sin(a)], null, GOLD, 0.45, 0.05); } });
    }
    for (i = 0; i < 9000; i++) { // the window over the altar
      a = r() * 2 * PI; q = Math.sqrt(r()) * 2.1; var slice = Math.floor(a / (PI / 6)), ring = q > 1.05; if (Math.abs(a / (PI / 6) - slice - 0.5) > 0.44 || Math.abs(q - 1.05) < 0.07 || q < 0.25) continue;
      c.dot([Math.cos(a) * q, 7.3 + Math.sin(a) * q, -21], null, [[1, 0.25, 0.22], [0.25, 0.50, 1], [1, 0.72, 0.25]][(slice + (ring ? 1 : 0)) % 3], 0.8 + 0.4 * r(), 0.07, 0, 0.15);
    }
    for (k = 0; k < 7; k++) for (i = 0; i < 2100; i++) { var x = (r() - 0.5) * 6.6, edge = i % 3 === 0, carpet = Math.abs(x) < 0.95; c.dot([x, k * 0.19 - (edge ? 0 : 0), -4.4 - k * 0.55 - (edge ? 0.02 * r() : 0.55 * r())], null, carpet ? [1, 0.08, 0.05] : mix3(STONE, GOLD, 0.5), (edge ? 0.9 : 0.28) * (carpet ? 0.8 : 1), 0.035); } // steps
    for (i = 0; i < 15000; i++) { z = 3.5 - 7.9 * r(); x = (r() - 0.5) * 1.9; c.dot([x, 0, z], null, [1, 0.08, 0.05], (0.35 + 0.35 * r()) * (Math.abs(Math.abs(x) - 0.88) < 0.04 ? 2 : 1), 0.030); }
    for (i = 0; i < 7000; i++) { z = 3.5 - 7.9 * r(); x = (r() < 0.5 ? -1 : 1) * (0.98 + 2.4 * r()); c.dot([x, 0, z], null, mix3(STONE, GOLD, 0.4), 0.14 + 0.16 * r(), 0.035); }
    [1, -1].forEach(function (s) {
      for (k = 0; k < 7; k++) { // candles, and behind them the guests
        z = 1.6 - k * 1.25; x = s * 1.45; c.line([[x, 0, z], [x, 1.15, z]], 70, GOLD, 0.55, 0.03, 0.02);
        for (i = 0; i < 90; i++) { q = r(); a = r() * 2 * PI; c.dot([x + Math.cos(a) * 0.035 * (1 - q), 1.18 + q * 0.17, z + Math.sin(a) * 0.035 * (1 - q)], null, mix3([1, 0.94, 0.7], [1, 0.5, 0.15], q), 1.5, 0.022, 0, 0.3); }
        for (j = 0; j < 2; j++) { var gx = s * (2.15 + j * 0.75 + 0.2 * r()), gz = z - 0.5 * r(), h = 1.55 + 0.25 * r(), col = [[0.45, 0.30, 0.55], [0.60, 0.28, 0.25], [0.30, 0.38, 0.60], [0.55, 0.45, 0.30]][Math.floor(r() * 4)]; c.skin(K.loft([[0, gx, gz, 0.36, 0.30], [h * 0.5, gx, gz, 0.20, 0.20], [h * 0.80, gx, gz, 0.20, 0.14], [h * 0.86, gx, gz, 0.07, 0.07]]), 620, function () { return [col[0], col[1], col[2], 0.55]; }); c.skin(egg([gx, h * 0.95, gz], [0.12, 0.15, 0.11]), 170, function () { return [0.5, 0.32, 0.2, 0.7]; }); }
      }
    });
  }

  /** A place on a round heart, or now and then in it. */
  function heart(r) {
    function out(x, y) { var k = x * x + y * y - 1; return k * k * k - x * x * y * y * y > 0; }
    for (;;) {
      var x = 2.4 * r() - 1.2, y = 2.3 * r() - 1.05, far = Math.hypot(x, y), lo = 0, hi = 1.6, i, m; if (out(x, y) || far < 1e-3) continue;
      for (i = 0; i < 14; i++) { m = (lo + hi) / 2; if (out(x / far * m, y / far * m)) hi = m; else lo = m; }
      var s = far / lo; if (r() < 0.20) { s = 1 - 0.035 * r(); x *= s * lo / far; y *= s * lo / far; }
      return [x / 1.14, y / 1.14, (r() < 0.5 ? -1 : 1) * 0.46 * Math.sqrt(Math.max(0, 1 - s * s))];
    }
  }

  // ---- The scene ----

  function Knight(options) { Scene.call(this, options); this.turned = 0; }
  Knight.prototype = Object.create(Scene.prototype);

  Knight.prototype.steps = function* () {
    var gl = this.gl, me = this, o = this.options, i, j, r = Random(41);
    this.half = gl.getExtension('EXT_color_buffer_float') || gl.getExtension('EXT_color_buffer_half_float');
    gl.getExtension('OES_texture_float_linear');
    var P = { dust: [G.VS_DUST, G.FS_DUST], steel: [VS_STEEL, G.FS_DUST], solid: [G.VS_DUST, G.FS_SOLID], field: [VS_FIELD, G.FS_DUST], soil: [VS_FIELD, FS_PLAIN], fall: [VS_FALL, G.FS_DUST], petal: [VS_PETAL, G.FS_DUST], telling: [VS_TELL, G.FS_DUST], eyes: [VS_EYES, G.FS_DUST], number: [G.VS_NUMBER, G.FS_DUST], glow: [G.VS_GLOW, G.FS_GLOW], sky: [G.VS_FLAT, G.FS_SKY], veil: [G.VS_FLAT, G.FS_VEIL], blur: [G.VS_FLAT, G.FS_BLUR], show: [G.VS_FLAT, G.FS_SHOW] };
    Object.keys(P).forEach(function (k) { me[k] = me.program(P[k][0], P[k][1]); });
    this.quad = this.load(new Float32Array([-0.5, -0.5, 0.5, -0.5, -0.5, 0.5, 0.5, 0.5]), [2]);
    function make(seed, build) { var c = new Cloud(seed); build(c); return me.cloud(c); }
    this.castle = make(1, buildCastle); yield;
    this.rocks = make(2, buildRocks); this.cliff = make(3, buildCliff); yield;
    this.clouds = make(16, buildClouds); yield;
    this.flowers = this.load(growField(r), [4, 3, 3, 2]); yield;
    var A = 60, B = 110, v = new Float32Array((A + 1) * (B + 1) * 12), e = new Uint32Array(A * B * 6), k = 0;
    for (j = 0; j <= B; j++) for (i = 0; i <= A; i++) v.set([(i / A - 0.5) * 2.06, 1.2 * Math.pow(FAR / 1.2, j / B)], (j * (A + 1) + i) * 12);
    for (j = 0; j < B; j++) for (i = 0; i < A; i++) { var q = j * (A + 1) + i; e.set([q, q + 1, q + A + 1, q + 1, q + A + 2, q + A + 1], k); k += 6; }
    this.cloth = this.load(v, [4, 3, 3, 2]); gl.bindVertexArray(this.cloth.vao); gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, e, gl.STATIC_DRAW); gl.bindVertexArray(null); this.cloth.many = e.length; yield;
    var falls = [[-20.5, 2.3], [-16.5, 1.2], [-11.5, 1.6]], d = new Float32Array(26000 * 8);
    for (i = 0; i < 26000; i++) { var f = falls[i % 7 < 3 ? 0 : i % 7 < 5 ? 1 : 2]; d.set([f[0], -77.5, cliff(f[0]) - 0.4, f[1], r(), r(), r(), r()], i * 8); }
    this.water = this.load(d, [4, 4]);
    this.sun = make(5, function (c) { for (i = 0; i < 7000; i++) { var a = i * 2.399963, q = Math.sqrt((i + 0.5) / 7000); c.dot([Math.cos(a) * q, Math.sin(a) * q, 0], null, mix3([1, 0.62, 0.22], [1, 0.82, 0.46], c.rnd() * 0.6 + 0.4 * Math.sin(a) * q), 0.65 + 0.5 * c.rnd(), 0.024, 0, 0.05); } });
    this.stars = make(4, function (c) { for (i = 0; i < 1800; i++) { var a = c.rnd() * 2 * PI, b = Math.asin(0.12 + 0.88 * Math.pow(c.rnd(), 0.8)), k = Math.pow(c.rnd(), 3); c.dot([Math.cos(a) * Math.cos(b) * 900, Math.sin(b) * 900, Math.sin(a) * Math.cos(b) * 900], null, mix3([0.86, 0.82, 1], [1, 0.86, 0.66], c.rnd()), 0.25 + 1.1 * k, 1.8 + 3 * k, 0, 0.3); } });
    yield;
    // Petals: each has a place of its own in the air.
    d = []; for (i = 0; i < 760; i++) {
      var own = [r(), r(), r(), (i + 0.5) / 760, r(), r(), r(), r()], whole = i % 6 === 0;
      for (j = 0; j < (whole ? 170 : 72); j++) { var a = r() * 2 * PI, s = Math.sqrt(r()), lob = whole ? 0.55 + 0.45 * Math.abs(Math.sin(a * 2.5)) : 1, x = Math.cos(a) * s * lob * (whole ? 1.25 : 1), z = Math.sin(a) * s * lob * (whole ? 1.25 : 0.62); d.push.apply(d, own.concat([x, 0.35 * x * x + (whole ? 0.25 * s : 0), z, r(), r()])); }
    }
    this.petals = this.load(new Float32Array(d), [4, 4, 3, 2]); yield;
    this.man = make(10, buildKnight); yield;
    this.cape = make(14, buildCape); this.sword = make(15, buildSword); yield;
    this.horse = make(6, buildHorse); this.banner = make(7, buildBanner); yield;
    for (var wait = this.compiled(); !wait.next().done;) yield;
    this.covered = true; yield;

    this.hall = make(8, buildHall); yield;
    this.bride = make(11, buildBride); yield;
    this.prince = make(12, buildPrince); this.veil_ = make(17, buildVeil); this.love = make(18, buildLove); yield;
    this.stone = make(13, function (c) { c.skin(egg([-0.66, 0.14, -0.10], [0.44, 0.52, 0.46]), 7000, function (p, n) { var k = 0.5 + 0.5 * wave(p[0] * 9 + p[1] * 14, 2); return n[1] > 0.5 && k > 0.4 ? [0.34, 0.42, 0.16, 0.7] : [STONE[0], STONE[1], STONE[2], 0.25 + 0.4 * k]; }); });
    // The picture of his eyes: grains all over it, and more of them where the eyes and the tears are.
    d = new Float32Array(180000 * 6); k = 0;
    function grain(u, v) { d.set([u, v, r(), r(), r(), r()], k * 6); k++; }
    for (j = 0; j < 300; j++) for (i = 0; i < 260; i++) grain((i + r()) / 260 * 2.3 - 1.15, (j + r()) / 300 * 3.9 - 1.80);
    while (k < 180000) grain((r() - 0.5) * 1.96, -0.33 + 0.72 * r());
    this.look_ = this.load(d, [2, 4]); yield;
    var spots = K.letters(o.name, Math.round(GRAINS * 0.9), 6.6, 3.0, r), at = spots.at, all = new Float32Array(GRAINS * 10);
    for (i = at.length - 1; i > 0; i--) { j = Math.floor(r() * (i + 1)); var y = at[i]; at[i] = at[j]; at[j] = y; }
    for (i = 0; i < GRAINS; i++) { var p = at[i % at.length] || [0, 0], again = i >= at.length ? spots.gap : 0, h = heart(r); all.set([p[0] + (r() - 0.5) * again, p[1] + (r() - 0.5) * again, (r() - 0.5) * 0.08, h[0], h[1], h[2], r(), r(), r(), r()], i * 10); }
    this.grains = this.load(all, [3, 3, 4]); this.grainGap = clamp(spots.gap, 0.02, 0.07); yield;
    for (i = 0; i < 6; i++) { this.draw([1, 4.5, 7.5, 10.5, 13, YES + 3][i], 0, true); yield; } // so that the graphics card loads it all now
    this.ready = true;
  };

  // Time; where the eye is; yaw and pitch; how far up the picture is moved.
  var VIEWS = [
    [[0, 0.1, 2.0, 0, 0.01, -0.03, -0.18], [0.5, 0.2, 2.2, -1.5, 0.00, -0.03, -0.18], [HALL + 0.1, 3, 29, -36, 0.00, -0.02, 0]],
    [[HALL - 0.1, 0, 2.9, -2.6, 0.06, 0.06, 0], [4.6, 0, 3.0, 3.6, 0.02, 0.06, 0], [EYES, 0, 3.05, 5.2, 0, 0.06, 0]],
    [[EYES - 0.1, 0, 0, 2.62, 0, 0, 0.16], [FIELD, 0, 0, 2.28, 0, 0, 0.16]],
    [[FIELD - 0.1, 0.4, 4.2, 1.0, 0.05, 0.30, -0.10], [CHORUS - 0.2, 0.0, 1.95, -0.9, 0.045, 0.02, -0.14], [WAIT, -0.05, 1.85, -1.2, 0.045, 0.02, -0.14], [STAY, -0.25, 1.65, -1.6, 0.03, 0.01, -0.14]]
  ];
  Knight.prototype.look = function (T, yes, time, aspect, place) {
    var tall = aspect < 1 ? 0.62 : 0.46, wide = tall * aspect, me = this;
    if (place === 2 && aspect > 1) { tall = 0.40; wide = tall * aspect; }
    if (!this.path) this.path = VIEWS.map(function (V) { var when = V.map(function (v) { return v[0]; }); return [1, 2, 3, 4, 5, 6].map(function (k) { return K.curve(when, V.map(function (v) { return v[k]; })); }); });
    var V = VIEWS[place], t = clamp(T, V[0][0], V[V.length - 1][0]), p = this.path[place].map(function (f) { return f(t); });
    if (yes >= COMES) p = [0, 1.75 - 0.15 * smooth(yes, 1, 6), 0.9 - 0.7 * smooth(yes, 1, 7), 0.045, -0.02, -0.18];
    var calm = place === 2 ? 0.25 : 1, yaw = p[3] + 0.014 * calm * Math.sin(time * 0.23), pitch = p[4] + 0.005 * calm * Math.sin(time * 0.31), shift = p[5] * (aspect > 1 && place !== 2 ? 0.7 : 1), eye = [p[0], p[1], p[2]];
    if (place === 2 && aspect < 1) eye[2] *= Math.max(1, 0.5 / aspect); // both eyes are always in the picture
    this.far = [mix(10, 30, smooth(T, 0.5, 2.5)), 11, eye[2] + 0.1, 7.5][place]; this.lens = [0.010, 0.016, 0.004, 0.009][place];
    var f = [-Math.sin(yaw) * Math.cos(pitch), -Math.sin(pitch), -Math.cos(yaw) * Math.cos(pitch)], r = [Math.cos(yaw), 0, -Math.sin(yaw)], u = M.cross(r, f);
    var view = new Float32Array([r[0], u[0], -f[0], 0, r[1], u[1], -f[1], 0, r[2], u[2], -f[2], 0, -M.dot(r, eye), -M.dot(u, eye), M.dot(f, eye), 1]), n = 0.12, z = 1600;
    this.shift = shift += this.raise;
    this.view = times(new Float32Array([1 / wide, 0, 0, 0, 0, 1 / tall, 0, 0, 0, -shift, (z + n) / (n - z), -1, 0, 0, 2 * z * n / (n - z), 0]), view);
    this.eye = eye; this.right = r; this.up = u; this.to = f; this.tan = [wide, tall]; this.at = add(eye, mul(f, this.far)); this.px = this.h / 2 / tall;
  };

  Knight.prototype.draw = function (t, time, unseen) {
    var gl = this.gl, canvas = this.canvas, dpr = Math.min(window.devicePixelRatio || 1, 2) * this.fine, a;
    var w = Math.max(2, Math.round((canvas.clientWidth || 390) * dpr)), h = Math.max(2, Math.round((canvas.clientHeight || 780) * dpr));
    if (unseen) { w = 64; h = 128; }
    if (canvas.width !== w || canvas.height !== h) { canvas.width = w; canvas.height = h; }
    this.room(w, h);
    this.time = time; this.least = Math.max(1.6, 1.15 * Math.min(w / 390, h / 780));
    this.raise = (this.mood || {}).raise || 0;
    var yes = t >= YES ? t - YES : -1, T = yes >= 0 ? STAY : Math.max(0, t), place = T < HALL ? 0 : T < EYES ? 1 : T < FIELD ? 2 : 3, field = place === 0 || place === 3;
    this.look(T, yes, time, w / h, place);

    gl.bindFramebuffer(gl.FRAMEBUFFER, this.pictures[0].f); gl.viewport(0, 0, w, h);
    gl.disable(gl.BLEND); gl.disable(gl.DEPTH_TEST); gl.depthMask(true); gl.clear(gl.DEPTH_BUFFER_BIT);
    a = this.use(this.sky);
    gl.uniform3fv(a.uTo, this.to); gl.uniform2fv(a.uTan, this.tan); gl.uniform1f(a.uShift, this.shift); gl.uniform1f(a.uOpen, field ? 1 : 0); gl.uniform1f(a.uMidY, place === 2 ? 0.2 : 0.15);
    if (field) { gl.uniform3f(a.uTop, 0.026, 0.014, 0.024); gl.uniform3f(a.uLow, 0.215, 0.105, 0.046); gl.uniform3f(a.uGround, 0.04, 0.014, 0.006); gl.uniform3f(a.uWarm, 0.62, 0.34, 0.10); }
    else { gl.uniform3f(a.uTop, 0.008, 0.005, 0.005); gl.uniform3fv(a.uLow, place === 1 ? [0.050, 0.022, 0.010] : [0.020, 0.009, 0.004]); gl.uniform3f(a.uGround, 0, 0, 0); gl.uniform3f(a.uWarm, 0, 0, 0); }
    gl.bindVertexArray(this.quad.vao); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
    gl.enable(gl.DEPTH_TEST); gl.depthFunc(gl.LEQUAL); gl.enable(gl.BLEND); gl.blendFunc(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA);
    if (place === 2) this.drawEyes(T, time); else if (place === 1) this.drawHall(T, time); else this.drawField(T, yes, time, place);

    gl.disable(gl.DEPTH_TEST);
    // Between the places it is dark for a moment.
    var cut = Math.min(smooth(Math.abs(T - HALL), 0.02, 0.35), smooth(Math.abs(T - EYES), 0.02, 0.45), smooth(Math.abs(T - FIELD), 0.02, 0.45), yes < 0 ? 1 : smooth(Math.abs(yes - COMES), 0.02, 0.5)), dim = (this.dim == null ? 1 : this.dim) * cut;
    if (dim < 0.995) { a = this.use(this.veil); gl.blendFunc(gl.ZERO, gl.SRC_COLOR); gl.uniform3f(a.uC, dim, dim, dim); gl.bindVertexArray(this.quad.vao); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4); gl.blendFunc(gl.ONE, gl.ONE); }
    this.inFront(0.42, 0.105);
    this.finish(T > CHORUS && yes < 0 ? 0.5 * Math.exp(-(T - CHORUS) * 3.2) : 0);
  };

  Knight.prototype.drawEyes = function (T, time) {
    var gl = this.gl, t = T - EYES, a;
    gl.blendFunc(gl.ONE, gl.ONE); gl.disable(gl.DEPTH_TEST);
    function run(t, from, long, to) { var k = clamp((t - from) / long, 0, 1); return [mix(0.098, to, k * k * (0.35 + 0.65 * k)), smooth(t, from - 0.55, from + 0.05)]; } // it gathers, waits, and runs
    var one = run(t, 1.25, 1.35, 0.315), two = run(t, 1.95, 1.25, 0.285), lid = 1 - 0.96 * bell(t - 0.62, 0.085) - 0.30 * bell(t - 1.3, 0.16) - 0.90 * smooth(t, 2.85, 3.35);
    a = this.use(this.eyes); gl.uniform1f(a.uShow, 1); gl.uniform1f(a.uSize, 0.0115);
    gl.uniform4f(a.uTear, one[0], one[1], two[0], two[1] * 0.9); gl.uniform4f(a.uLook, 0.010 * smooth(t, 0.66, 0.74) - 0.014 * smooth(t, 1.5, 1.62) + 0.0015 * Math.sin(time * 9), 0.010 * smooth(t, 1.5, 1.62) + 0.0012 * Math.sin(time * 7), clamp(lid, 0.03, 1), smooth(t, 0.4, 1.3));
    gl.bindVertexArray(this.look_.vao); gl.drawArrays(gl.POINTS, 0, this.look_.count);
  };

  Knight.prototype.drawHall = function (T, time) {
    var gl = this.gl, a, me = this, step = smooth(T, HALL, EYES) * 0.25, S = 1.5;
    function beside(s) { return chain(move([s * 0.42, 6 * 0.19, -7.95 - step], S), turnY(PI / 2)); }
    // Hand in hand, with their backs to us; now and then she looks at him.
    var b = 0.005 * Math.sin(time * 1.6), her = K.pose({ hips: [0, 0.915 + b, 0], lean: 0.02, neck: 0.575, long: [0.255, 0.235], shoulder: [0.405, 0.132], tilt: 0.05, nod: 0, look: -0.45 * smooth(T, 3.6, 4.4), sway: 0.02 * Math.sin(time), hands: [still([0.10, 0.92, 0.28], [0.3, -0.8, 0.5], [0, 0, 1], [-0.6, 0, 0.5]), still([0.16, 1.05, -0.13], [0.9, 0, 0.3], [0, 1, 0], [-0.4, -0.6, -0.4])] });
    var he = K.pose({ hips: [0, 0.975 + b, 0], lean: 0.02, neck: 0.60, long: [0.28, 0.25], shoulder: [0.425, 0.183], tilt: 0, nod: 0, look: 0.35 * smooth(T, 3.2, 4.0), hands: [still([0.16, 1.04, 0.15], [0.9, 0, -0.3], [0, 1, 0], [-0.4, -0.6, 0.4]), still([0.08, 0.80, -0.30], [0.1, -1, 0], [0, 0, -1], [-0.6, 0, -0.5])], feet: [{ at: [0, 0.085, 0.10], bend: [1, 0, 0], turn: 0 }, { at: [0, 0.085, -0.10], bend: [1, 0, 0], turn: 0 }] });
    function on(m, bones) { return bones.map(function (x) { return times(m, x); }); }
    var A = on(beside(-1), her), B = on(beside(1), he), mine = on(chain(move([0.66, 0, 1.75], 1.22), turnY(PI / 2 + 0.08)), poseStanding(T));
    function him(a) { me.light(a, [-0.45, 0.35, -0.80], [1.15, 0.78, 0.42], [0.070, 0.055, 0.060], [1.7, 1.15, 0.62]); me.paint(a, me.man, { bones: mine, air: 0.28 }); }
    function people(a) {
      me.light(a, [-0.5, 0.3, -0.7], [0.9, 0.62, 0.36], [0.10, 0.075, 0.06], [1.5, 1.0, 0.55]); me.paint(a, me.cape, { model: chain(mine[0], turnZ(-0.05)), air: 0.28 });
      me.light(a, [0.1, 0.55, -0.6], [1.0, 0.85, 0.65], [1.15, 0.98, 0.84], [1.5, 1.1, 0.7]); me.paint(a, me.bride, { bones: A, air: 0.6, bright: 1.6 }); me.paint(a, me.veil_, { model: chain(move([A[1][12], A[1][13], A[1][14]], S), turnY(PI / 2)), air: 0.6, bright: 1.6 }); me.paint(a, me.prince, { bones: B, air: 0.6, bright: 1.3 });
      
    }
    a = this.use(this.solid); gl.uniform1f(a.uSolid, 1); people(a); him(a);
    gl.blendFunc(gl.ONE, gl.ONE); gl.depthMask(false);
    a = this.use(this.dust); gl.uniform1f(a.uSolid, 0); this.light(a, [0, 0.8, 0.5], [0.5, 0.4, 0.3], [0.35, 0.3, 0.3], [0.6, 0.45, 0.3]); this.paint(a, this.hall, { bright: 2.3 }); people(a); a = this.use(this.steel); gl.uniform1f(a.uSolid, 0); him(a);
    this.shine([0, 7.3, -20.5], 7.5, [1, 0.72, 0.50], 0.34); this.shine([0, 2.8, -9.2], 4.5, [1, 0.82, 0.6], 0.20);
    for (var k = 0; k < 7; k++) for (var s = -1; s < 2; s += 2) this.shine([s * 1.45, 1.27, 1.6 - k * 1.25], 0.9, [1, 0.62, 0.26], 0.26 + 0.05 * Math.sin(time * (7 + k) + k * 3 + s));
    this.rain([0, 5.5, -7], [7, 10, 10], 0.5, 0.16, time * 0.7, 0);
  };

  /** Petals in the air: where, how many of them (0..1), how far they have fallen. */
  Knight.prototype.rain = function (mid, box, show, many, fall, side, quiet) {
    if (many <= 0 || show <= 0) return;
    var gl = this.gl, a = this.use(this.petal);
    gl.uniform4fv(a.uQuiet, quiet || [1, 0, 1, 0]); gl.uniform3fv(a.uMid, mid); gl.uniform3fv(a.uBox, box); gl.uniform1f(a.uShow, show); gl.uniform1f(a.uMany, many); gl.uniform1f(a.uFall, fall); gl.uniform1f(a.uSide, side);
    gl.bindVertexArray(this.petals.vao); gl.drawArrays(gl.POINTS, 0, this.petals.count);
  };

  Knight.prototype.drawField = function (T, yes, time, place) {
    var gl = this.gl, a, me = this, riding = place === 0, together = yes >= COMES, low = riding ? SUN0 : SUN;
    function on(m, bones) { return bones.map(function (x) { return times(m, x); }); }
    function stand(x, z, turn, s) { return chain(move([x, ground(x, z), z], s || LARGE), turnY(turn)); }
    var horse, mine, pole, her = null, rock, cape = null, hill = riding ? move([CASTLE[0] * (1 - 1.75) + 1.5, 2, CASTLE[2] * (1 - 1.75)], 1.75) : undefined, blade = stand(together ? -1.75 : HIM[0] - 1.45, together ? -8.3 : HIM[2] - 0.75, 0.5);
    if (riding) { horse = stand(RIDER[0], RIDER[2], 0.42, 1.25); mine = on(horse, poseRiding(time)); cape = chain(mine[0], turnZ(-0.16 - 0.03 * Math.sin(time * 1.4)), move([0, 0.14, 0], 0.72)); pole = chain(horse, move([0.44, 2.12, 0.36]), turnY(0.25 + 0.16 * Math.sin(time * 1.3)), turnZ(0.03 * Math.sin(time * 0.9))); }
    else if (together) {
      mine = on(stand(-0.90, -7.4, 0), poseKneeling(time)); cape = chain(mine[0], turnZ(-0.16)); var b = 0.005 * Math.sin(time * 1.6);
      her = on(stand(0.64, -7.4, PI), K.pose({ hips: [0, 0.915 + b, 0], lean: 0.10, neck: 0.575, long: [0.255, 0.235], shoulder: [0.405, 0.132], tilt: 0.06 * Math.sin(time * 0.7), nod: -0.22, look: 0, sway: 0.03 * Math.sin(time * 0.9), hands: [still([0.44, 0.99 + b, 0.08], [1, -0.25, 0], [0, 1, 0], [-0.2, -1, 0.4]), still([0.10, 0.84, -0.24], [0.2, -1, 0], [0, 0, -1], [-0.5, -0.2, -0.7])] }));
    } else { mine = on(stand(HIM[0], HIM[2], 0.10), poseLying(time)); rock = stand(HIM[0], HIM[2], 0.10); }
    function ground_(a) { gl.uniform1f(a.uWide, me.tan[0] * 1.30 + 0.02); gl.uniform1f(a.uShow, 1); gl.uniform1f(a.uWind, 0.5 * bell(T - CHORUS, 1.2)); }
    function far(a) {
      me.light(a, riding ? [-0.72, 0.30, 0.50] : [0.72, 0.30, 0.50], [1.45, 1.06, 0.62], [0.30, 0.20, 0.14], [0.9, 0.62, 0.32]); me.paint(a, me.castle, { model: hill, air: 0.7, bright: 3.1 }); me.paint(a, me.rocks, { model: hill, air: 0.7, bright: 1.2 }); if (!riding) me.paint(a, me.cliff, { air: 0.7, bright: 1.5 });
    }
    function him(a) { // in steel
      me.light(a, riding ? [-0.55, 0.50, 0.35] : [0.75, 0.50, 0.42], [1.9, 1.38, 0.80], [0.19, 0.155, 0.19], [1.6, 1.08, 0.58]); me.paint(a, me.man, { bones: mine, air: 0.30 });
      if (!riding) me.paint(a, me.sword, { model: blade, air: 0.15 });
    }
    function near(a) {
      if (riding) { me.light(a, [-0.5, 0.55, 0.45], [2.5, 1.75, 1.05], [0.30, 0.20, 0.15], [2.0, 1.3, 0.66]); me.paint(a, me.horse, { model: horse, air: 0.3 }); me.paint(a, me.banner, { model: pole }); }
      if (cape) { me.light(a, [0.5, 0.6, 0.45], [1.3, 0.92, 0.62], [0.30, 0.22, 0.20], [0.9, 0.52, 0.26]); me.paint(a, me.cape, { model: cape, air: 0.3 }); }
      if (rock) me.paint(a, me.stone, { model: rock, air: 0.8 });
      if (her) { me.light(a, [-0.3, 0.6, 0.65], [1.5, 1.25, 0.95], [1.25, 1.00, 0.86], [1.9, 1.35, 0.85]); me.paint(a, me.love, { bones: her, air: 0.6, bright: 1.7 }); }
    }
    a = this.use(this.solid); gl.uniform1f(a.uSolid, 1); far(a);
    a = this.use(this.soil); gl.uniform1f(a.uSolid, 1); ground_(a); gl.bindVertexArray(this.cloth.vao); gl.drawElements(gl.TRIANGLES, this.cloth.many, gl.UNSIGNED_INT, 0);
    a = this.use(this.solid); gl.uniform1f(a.uSolid, 1); near(a); him(a);

    gl.blendFunc(gl.ONE, gl.ONE); gl.depthMask(false);
    a = this.use(this.dust); gl.uniform1f(a.uSolid, 0);
    this.paint(a, this.stars, { show: 0.45 }); this.paint(a, this.clouds, { model: move([2.5 * Math.sin(time * 0.03), 0, 0]) }); this.paint(a, this.sun, { model: move(low, 17), size: 17, bright: 3.2 });
    far(a); near(a);
    a = this.use(this.steel); gl.uniform1f(a.uSolid, 0); him(a);
    if (!riding) { a = this.use(this.fall); gl.uniform1f(a.uShow, 1); gl.bindVertexArray(this.water.vao); gl.drawArrays(gl.POINTS, 0, this.water.count); }
    a = this.use(this.field); gl.uniform1f(a.uSolid, 0); ground_(a); gl.bindVertexArray(this.flowers.vao); gl.drawArrays(gl.POINTS, 0, this.flowers.count);
    this.shine(low, 130, [1, 0.66, 0.28], 0.60); if (!riding) this.shine([-17, 2, -74], 14, [1, 0.80, 0.70], 0.16);
    gl.disable(gl.DEPTH_TEST); this.shine([mine[0][12], mine[0][13] + 0.3, mine[0][14] + 0.4], 3.4, [1, 0.72, 0.45], 0.10); gl.enable(gl.DEPTH_TEST);

    var rain = riding ? 0.05 : together ? 0.55 : smooth(T, CHORUS - 1.6, CHORUS + 0.6) * mix(1, 0.55, smooth(T, WAIT, WAIT + 5)) + 0.02;
    this.rain([0, 4.4, -5.5], [9, 10.5, 12], 1, rain, time * 0.95, time * 0.10, [0.95, 0.60, 0.13, yes < 0 ? smooth(T, CHORUS - 0.6, CHORUS + 0.6) * (1 - smooth(T, WAIT, WAIT + 1)) : 0]);

    if (yes < 0 ? T > CHORUS - 2.2 : together) {
      a = this.use(this.telling);
      var d = 11, mid = add(add(this.eye, mul(this.to, d)), mul(this.up, d * this.tan[1] * (0.60 - this.shift))), s = d * Math.min(this.tan[0] / 3.6, this.tan[1] * 0.125), r = this.right, u = this.up, f = this.to;
      gl.uniformMatrix4fv(a.uPlane, false, new Float32Array([r[0] * s, r[1] * s, r[2] * s, 0, u[0] * s, u[1] * s, u[2] * s, 0, -f[0] * s, -f[1] * s, -f[2] * s, 0, mid[0], mid[1], mid[2], 1]));
      var H = d * Math.min(this.tan[0] * 0.56, this.tan[1] * 0.30) * (1 + 0.045 * Math.pow(Math.max(0, Math.sin(time * 4.2)), 6) * smooth(yes, 4.5, 5.5)), at = add(add(this.eye, mul(this.to, d)), mul(this.up, d * this.tan[1] * (0.52 - this.shift)));
      gl.uniformMatrix4fv(a.uHeart, false, chain(move(at, H), turnY(0.35 * Math.sin(time * 0.6))));
      gl.uniform1f(a.uT, T - CHORUS + 2.2); gl.uniform1f(a.uDrop, yes >= 0 ? 0 : T - WAIT + 0.6); gl.uniform1f(a.uYes, together ? Math.max(0, yes - COMES - 0.5) : -1); gl.uniform1f(a.uShow, 1); gl.uniform1f(a.uSize, this.grainGap * s * this.px / d * 1.15);
      gl.bindVertexArray(this.grains.vao); gl.drawArrays(gl.POINTS, 0, this.grains.count);
      if (together) this.shine(at, H * 2.2, [1, 0.26, 0.16], 0.26 * smooth(yes, 3, 5.5));
    }
  };

  window.lovePlaces.knight = {
    Scene: Knight, parts: PARTS, over: STAY, hold: 2.2, // he looks at the castle until all of it is there
    rest: function () {}, home: function () {}, run: function () {}
  };
})();
