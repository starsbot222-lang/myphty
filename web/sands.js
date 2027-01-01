/* Golden sands: an hourglass is turned over, its sand becomes a desert with a caravan, the sand
 * becomes the Registan, then her name, and then two dance in front of it. With "yes" the sand
 * runs upwards and becomes a heart. All of it of tiny particles.
 * It is made with the tools of paris.js, which has to be loaded first.
 */
(function () {
  'use strict';
  var K = window.loveKit, M = K.math, G = K.shaders, Scene = K.Scene, Cloud = K.Cloud, Random = K.Random;
  var clamp = M.clamp, mix = M.mix, smooth = M.smooth, mix3 = M.mix3, add = M.add, mul = M.mul, unit = M.unit, bell = M.bell, rgb = M.rgb;
  var move = M.move, turnX = M.turnX, turnY = M.turnY, turnZ = M.turnZ, chain = M.chain, put = M.put, times = M.times;
  var PI = Math.PI;

  // ---- When, in seconds after the press ----

  var TURNED = 1.5, DIVE = 2.9, DESERT = 3.5, CITY = 7.4; // the glass stands on its head; into the sand; the caravan; the Registan rises
  var CHORUS = 11.8, WALTZ = 18.0, STAY = 30; // the song's chorus; the two of them; all has been told
  var YES = 1e5, RISE = 0.9; // far away, as nobody knows when she says it; then the sand lifts one up to the glass
  var PARTS = [0, DESERT, CITY, CHORUS, WALTZ, YES];

  // ---- How large ----

  var BULB = 5.0, WAIST = 9.0;                 // the glass: its radius, half its height
  var APEX = 104, FAR = 360;                   // the desert is a fan that opens from behind the viewer
  var TRAIL = -14, SUN = [12, 0, -330];        // where the caravan goes; behind it the sun
  var SIDE = 20, BACK = -46, DANCE = [0, 0, 30], LARGE = 2.35;
  var GRAINS = 20000;
  var GOLD = [1, 0.66, 0.27], PALE = [1, 0.87, 0.62], DEEP = [0.80, 0.36, 0.12], TILE = [0.12, 0.66, 0.72], LAPIS = [0.10, 0.28, 0.72], BRICK = [0.95, 0.66, 0.36];

  // ---- The desert ----

  // Dunes with sharp crests. Where the Registan will stand they sink with `uFlat`. The same in duneAt().
  var DUNE = [
    'uniform float uFlat;',
    'float dune(vec2 p) {',
    '  float d = 104. - p.y, a = 1. - abs(sin(p.x * .055 + p.y * .075 + 1.1 * sin(p.y * .021 + p.x * .013 + 1.3)));',
    '  float b = 1. - abs(sin(p.x * .031 - p.y * .043 + 2. + .9 * sin(p.x * .02)));',
    '  float h = (5.5 * a * sqrt(a) + 3.5 * b * sqrt(b)) * mix(.30, .55, smoothstep(40., 130., d)) + .35 * sin(p.x * .21 + p.y * .13);',
    '  float r = (p.y + 14. + 4. * sin(p.x * .045 + .6)) / 13.; h = mix(h, 6.4 + .9 * sin(p.x * .09), exp(-r * r));',
    '  float town = uFlat * smoothstep(40., 27., abs(p.x)) * smoothstep(-78., -62., p.y) * smoothstep(50., 30., p.y);',
    '  return h * (1. - max(town, smoothstep(17., 7., length(p - vec2(0., 30.)))));',
    '}'].join('\n');
  function duneAt(x, z, flat) {
    var d = 104 - z, a = 1 - Math.abs(Math.sin(x * 0.055 + z * 0.075 + 1.1 * Math.sin(z * 0.021 + x * 0.013 + 1.3)));
    var b = 1 - Math.abs(Math.sin(x * 0.031 - z * 0.043 + 2 + 0.9 * Math.sin(x * 0.02)));
    var h = (5.5 * a * Math.sqrt(a) + 3.5 * b * Math.sqrt(b)) * mix(0.30, 0.55, smooth(d, 40, 130)) + 0.35 * Math.sin(x * 0.21 + z * 0.13);
    var r = (z + 14 + 4 * Math.sin(x * 0.045 + 0.6)) / 13; h = mix(h, 6.4 + 0.9 * Math.sin(x * 0.09), Math.exp(-r * r));
    var town = flat * (1 - smooth(Math.abs(x), 27, 40)) * smooth(z, -78, -62) * (1 - smooth(z, 30, 50));
    return h * (1 - Math.max(town, 1 - smooth(Math.hypot(x, z - 30), 7, 17)));
  }

  var VS_DESERT = G.HEAD + G.DOT + DUNE + [
    'layout(location=0) in vec2 aP; layout(location=1) in vec4 aR;', // across and how far away; numbers of its own
    'uniform mat4 uView; uniform vec3 uEye, uKey, uKeyC, uFill, uPool; uniform float uTime, uShow, uSolid, uWide, uWind;',
    'out vec4 vC;',
    'void main() {',
    '  float d = aP.y; vec2 g = vec2(aP.x * (d * uWide + 6.), 104. - d);',
    '  float fly = step(.90, aR.x) * (1. - uSolid), way = fract(aR.y + uTime * (.10 + .10 * aR.z));', // always some of it in the wind
    '  g.x += fly * way * (5. + d * .05);',
    '  float e = .25 + d * .006, h = dune(g), hx = dune(g + vec2(e, 0.)) - h, hz = dune(g + vec2(0., e)) - h;',
    '  float rip = sin(g.y * 2.6 + g.x * .9 + 2. * sin(g.x * .23 + g.y * .1)) * exp(-d * .016) * .16;',
    '  vec3 n = normalize(vec3(-hx / e - rip * .5, 1., -hz / e - rip)), p = vec3(g.x, h, g.y);',
    '  p.y += fly * (.15 + sin(way * 3.14) * (.4 + d * .010) * aR.w * (1. + uWind)) - uSolid * .05;',
    '  float far = length(uEye - p), k = max(dot(n, uKey), 0.);',
    '  vec3 c = mix(vec3(1., .68, .30), vec3(1., .82, .48), aR.z) * (uFill + uKeyC * k);',
    '  vec2 q2 = (g - vec2(0., 30.)) / vec2(11., 9.); c += vec3(1., .62, .26) * uPool.x * exp(-dot(q2, q2));',
    '  vec2 q3 = (g - vec2(0., -18.)) / vec2(24., 30.); c += vec3(1., .58, .24) * uPool.y * exp(-dot(q3, q3));',
    '  float haze = exp(-d * .0042); c = mix(uFill * 1.5 * vec3(1., .74, .46), c, haze);',
    '  gl_Position = uView * vec4(p, 1.); vBlur = 0.;',
    '  if (uSolid > .5) { vC = vec4(c * .17, uShow); return; }',
    '  vec2 s = dot_(uLeast * (1.0 + 1.7 * aR.w * aR.w * aR.w), gl_Position.w); gl_PointSize = s.x;',
    '  float blink = pow(max(0., sin(uTime * (.8 + 1.6 * aR.y) + aR.x * 90.)), 40.);',
    '  vC = vec4(c * 1.9 * (.55 + .9 * aR.w) * (1. + 3. * blink * step(.8, aR.z)) * mix(1., sin(way * 3.14) * 1.3, fly) * uShow * s.y, 1.);',
    '}'].join('\n');
  var FS_PLAIN = G.HEAD + 'in vec4 vC; out vec4 o; void main() { o = vC; }';

  // ---- The Registan, which the wind makes of sand ----

  var VS_TOWN = G.HEAD + G.DOT + [
    'layout(location=0) in vec3 aP; layout(location=1) in vec3 aN; layout(location=2) in vec3 aC; layout(location=3) in vec4 aS;',
    'uniform mat4 uView; uniform vec3 uEye, uKey, uKeyC, uFill, uRim; uniform float uTime, uShow, uSolid, uBuild; out vec4 vC;',
    'void main() {',
    '  float r = aS.y, r2 = fract(r * 57.31), r3 = fract(r * 917.7), r4 = fract(r * 3571.3);',
    '  float g = clamp((uBuild * 1.85 - aP.y / 25. * .9 - r * .45) / .42, 0., 1.); g = g * g * (3. - 2. * g);',
    '  vec3 n = aN; float body = step(1e-6, dot(n, n));',
    '  vec3 from = vec3(aP.x - 9. - 22. * r2, .2 + 2.5 * r3 * r3, aP.z + 16. * (r4 - .5));',
    '  vec3 p = mix(from, aP, g); float way = g * (1. - g) * 4.;',
    '  p += way * vec3(5. * sin(g * 5. + r * 6.28), 4.5 * r2, 5. * cos(g * 5. + r * 6.28));',
    // Even when it stands, the wind takes some of it along.
    '  float off = step(.965, r4) * step(.5, body) * (1. - uSolid), t = fract(r2 + uTime * (.07 + .07 * r3)); p += off * g * t * vec3(7., 1.6 * sin(t * 5. + r * 9.), 1.);',
    '  vec3 h = fract(sin(r * vec3(127.1, 311.7, 74.7) * 43.7) * 43758.5453) - .5;',
    '  vec3 e = uEye - p; float far = length(e), f = dot(n, e / far), gap = aS.x;',
    '  if (uSolid > .5) p -= n * gap * 1.2; else p += h * gap * .9;',
    '  vec4 q = uView * vec4(p, 1.); gl_Position = q; float px = gap * uPx / max(q.w, 1e-4);',
    '  vec3 c = aC * (uFill + uKeyC * max(dot(n, uKey), 0.)) + uRim * aC * pow(1. - clamp(f, 0., 1.), 3.);',
    '  c = mix(vec3(1., .62, .26) * 1.1, c, smoothstep(.6, 1., g));',
    '  if (uSolid > .5) { gl_PointSize = clamp(px * 2.7, 1., 60.); vC = vec4(c * .10, .92 * uShow); vBlur = 0.; if (g < .97 || body < .5 || f < 0.) gl_Position = vec4(2., 2., 2., 1.); return; }',
    '  vec2 d = dot_(px * (.55 + .5 * r3), q.w); gl_PointSize = d.x;',
    '  float blink = pow(max(0., sin(uTime * (1. + 2. * r) + r * 90.)), 30.);',
    '  vC = vec4(c * (.8 + .4 * r2 + aS.w * blink * 4.) * smoothstep(0., .06, g) * mix(1., sin(t * 3.14), off) * mix(1., smoothstep(-.02, .15, f), body * step(.98, g)) * uShow * d.y, 1.);',
    '}'].join('\n');

  // ---- The sand in the glass ----

  // How wide the glass is, at 0 in its waist and at 1 at its plates.
  var PROFILE = 'float girth(float v) { v = clamp(v, 0., 1.); return .045 + .955 * sqrt(clamp(1. - pow(1. - v, 2.3), 0., 1.)) * mix(pow(v / .07, .7), 1., step(.07, v)) * (1. - .22 * smoothstep(.80, 1., v)); }';
  function girth(v) { v = clamp(Math.abs(v), 0, 1); return 0.045 + 0.955 * Math.sqrt(clamp(1 - Math.pow(1 - v, 2.3), 0, 1)) * (v < 0.07 ? Math.pow(v / 0.07, 0.7) : 1) * (1 - 0.22 * smooth(v, 0.80, 1)); }
  var VS_FILL = G.HEAD + G.DOT + PROFILE + [
    'layout(location=0) in vec4 aR; layout(location=1) in vec4 aQ;',
    'uniform mat4 uView, uModel; uniform vec3 uEye; uniform float uTime, uShow, uUpper, uTop, uFlow, uHeap; out vec4 vC;',
    'void main() {',
    '  bool stream = aR.w < .11; float a = aR.y * 6.2832, side, y, w, light; vec3 n;',
    '  if (stream) {', // what is falling, or rising
    '    float t = fract(aR.x + uTime * (.9 + .25 * aR.z) * 1.1), low = .97 - uHeap; side = uTop > .5 ? -1. : 1.; y = mix(.02, low, t * t * .6 + t * .4); if (uFlow < 0.) y = mix(.02, low, 1. - t);',
    '    w = (.010 + .026 * y) * sqrt(aQ.x); n = vec3(0.); light = 1.9 * abs(uFlow) * (.6 + .4 * sin(t * 40. + aR.y * 60.));',
    '  } else {',
    '    float s = (aR.w - .11) / .89; bool first = s < uUpper; side = first ? 1. : -1.;',
    '    float much = first ? uUpper : 1. - uUpper, top = first ? uTop : 1. - uTop;', // whether its bulb is the upper one now
    '    bool skin_ = aQ.z < .40; float rr = skin_ ? sqrt(aQ.x) : pow(aQ.x, .10);',
    '    float hn = .82 * pow(much, .62) + .02, hp = .84 * pow(much, .72) + .01;',
    '    float vn = skin_ ? hn * (.80 + .20 * rr * rr) : hn * pow(aR.x, .55), vp = skin_ ? 1. - hp * (1.16 - .48 * rr) : 1. - hp * aR.x * .70;',
    '    y = mix(vp, vn, top); w = girth(y) * rr * .955; if (skin_ && top < .5) w = min(w, girth(1. - hp * .7) * rr);',
    '    n = skin_ ? normalize(vec3(cos(a) * .35 * (1. - 2. * top), side * (2. * top - 1.), sin(a) * .35 * (1. - 2. * top))) : vec3(cos(a), 0., sin(a));',
    '    light = skin_ ? 1.25 : 1.15;',
    '  }',
    '  vec3 p = vec3(cos(a) * w * ' + BULB.toFixed(1) + ', side * y * ' + WAIST.toFixed(1) + ', sin(a) * w * ' + BULB.toFixed(1) + ');',
    '  p = (uModel * vec4(p, 1.)).xyz; vec4 q = uView * vec4(p, 1.);',
    '  float lit = 1., see = 1.; if (dot(n, n) > .1) { n = normalize(mat3(uModel) * n); vec3 e = normalize(uEye - p); see = smoothstep(-.1, .25, dot(n, e)); lit = .34 + .9 * max(dot(n, normalize(vec3(-.55, .6, .6))), 0.); }',
    '  vec2 d = dot_(uLeast * (.8 + 1.1 * aQ.w * aQ.w), q.w); gl_PointSize = d.x; gl_Position = q;',
    '  float blink = pow(max(0., sin(uTime * (1. + 2. * aQ.y) + aR.x * 90.)), 34.) * step(.7, aQ.y);',
    '  vC = vec4(mix(vec3(1., .60, .22), vec3(1., .80, .46), aQ.w) * lit * see * light * (1. + 3. * blink) * .95 * uShow * d.y, 1.);',
    '}'].join('\n');

  // ---- The sand that tells her name, dances around the two, and becomes a heart ----

  var VS_TELL = G.HEAD + G.DOT + [
    'layout(location=0) in vec3 aP; layout(location=1) in vec3 aB; layout(location=2) in vec4 aR;',
    'uniform mat4 uView, uPlane, uHeart; uniform vec3 uFrom, uMid, uWord; uniform float uT, uFall, uYes, uTime, uShow, uSize; out vec4 vC;',
    'float ease(float k) { k = clamp(k, 0., 1.); return k * k * (3. - 2. * k); }',
    'void main() {',
    '  float r = aR.x, s = aR.y, u = aR.z, wild = step(aR.w, .22); vec3 p, c; float light, size;',
    '  if (uYes >= 0.) {',
    '    float k = clamp((uYes - 2.6 * r) / 1.7, 0., 1.), e = ease(k); vec3 to = (uHeart * vec4(aB, 1.)).xyz;',
    '    float a = s * 6.2832 + e * 5.; vec3 from = uFrom + vec3(cos(a), 0., sin(a)) * .35 * sqrt(u);',
    '    p = mix(from, to, vec3(e * e, e, e * e)) + sin(3.1416 * e) * vec3(cos(a), 0., sin(a)) * (.5 + .9 * u);',
    '    float again = fract(r * 7. + uTime * .35), w = wild * step(.995, k) * step(aR.w, .05);', // it goes on rising
    '    if (w > .5) { p = mix(uFrom, (uHeart * vec4(0., -.98, 0., 1.)).xyz, again) + vec3(sin(again * 9. + s * 6.28), 0., cos(again * 9. + s * 6.28)) * (.16 + .25 * u) * sin(again * 3.14); }',
    '    float edge = length(aB.xy); c = mix(mix(vec3(1., .30, .20), uWord, .35), vec3(1., .74, .42), clamp(u * u * .55 + (1. - e), 0., 1.)); c = mix(c, vec3(1., .74, .40), w);',
    '    light = 1.0 * smoothstep(0., .03, k) * (.55 + .75 * s) * (.75 + .6 * smoothstep(-.3, .9, aB.y - aB.x * .6)); size = uLeast * (.9 + 1.3 * u * u);',
    '  } else {',
    '    vec3 ground = vec3((r - .5) * 40., .2, mix(-38., 34., s)), told = (uPlane * vec4(aP + .012 * sin(uTime * 1.5 + aR.xyz * 50.), 1.)).xyz;',
    '    float g = ease((uT - .9 * u) / 1.7), loop_ = fract(r * 5.3 + uTime * .19);',
    '    if (wild > .5) g = min(ease(uT / 3.), 1.) * loop_;', // a veil that goes on rising to it
    '    p = mix(ground, told, vec3(g * g, g, g)); p.xz += sin(3.1416 * g) * vec2(sin(g * 6. + s * 6.28), cos(g * 6. + s * 6.28)) * 3.;',
    '    float f = ease((uFall - 1.4 * s) / 2.0), q = u, a = floor(r * 3.) * 2.0944 + q * 4.2 - uTime * (1.5 - .5 * q) + (s - .5) * .9;',
    '    vec3 ring = uMid + vec3(cos(a), 0., sin(a)) * (2.9 + 6.2 * q + (aR.w - .5) * 1.1) + vec3(0., .15 + 6.5 * pow(q, 1.9) + .5 * r, 0.);',
    '    p = mix(p, ring, f); p += sin(3.1416 * f) * vec3(sin(s * 40.) * 3., 2., cos(s * 40.) * 3.);',
    '    float wave = pow(max(0., sin(aP.x * 1.0 - aP.y * .4 - uTime * 2.)), 12.) * (1. - f);',
    '    c = mix(vec3(1., .66, .28), vec3(1., .88, .62), mix(.35 + .6 * s, .9 * s, f)) + wave * .5 * g * (1. - wild);',
    '    float name = smoothstep(.9, 1., g) * (1. - wild) * (1. - f);',
    '    light = smoothstep(0., .25, g) * mix(.60, 2.0, name) * mix(1., .62 * (1. - .40 * q), f); if (wild > .5) light *= mix(sin(3.1416 * loop_) * .9, 1., f);',
    '    size = mix(uLeast * (.9 + 1.2 * aR.w * aR.w), uSize * (.55 + .7 * s * s), name);',
    '  }',
    '  vec4 q4 = uView * vec4(p, 1.); vec2 d = dot_(size, mix(q4.w, uFocus.x, .999)); gl_PointSize = d.x; gl_Position = q4;',
    '  vC = vec4(c * light * (.85 + .15 * sin(uTime * (1. + 3. * r) + s * 50.)) * uShow * d.y * 1.25, 1.);',
    '}'].join('\n');

  // Sand all around the viewer, blown from one place to the next.
  var VS_GUST = G.HEAD + G.DOT + [
    'layout(location=0) in vec4 aR; uniform mat4 uView; uniform vec3 uEye, uFlow, uBox; uniform float uShow, uTime; out vec4 vC;',
    'void main() {',
    '  vec3 p = mod(aR.xyz * uBox + uFlow * (.6 + .8 * aR.w) + 1.2 * sin(uTime * (1. + aR.w) + aR.yzx * 40.), uBox) - uBox * .5, h = abs(p) / uBox * 2.;',
    '  float side = 1. - smoothstep(.7, 1., max(h.x, max(h.y, h.z))); vec4 q = uView * vec4(uEye + p, 1.);',
    '  vec2 d = dot_((.018 + .05 * aR.w * aR.w) * uPx / max(q.w, 1e-3), q.w); gl_PointSize = d.x; gl_Position = q;',
    '  vC = vec4(mix(vec3(1., .58, .20), vec3(1., .84, .54), fract(aR.w * 7.)) * side * d.y * uShow * smoothstep(.3, 1.6, q.w), 1.);',
    '}'].join('\n');

  // ---- The glass ----

  function buildGlass(c) {
    var ICE = rgb('FFE9C8'), i, k;
    [1, -1].forEach(function (s) {
      var f = function (u, v) { var a = u * 2 * PI, y = 0.01 + 0.985 * v, w = girth(y) * BULB; return [Math.cos(a) * w, s * y * WAIST, Math.sin(a) * w]; };
      f.mid = [0, s * WAIST * 0.55, 0];
      c.skin(f, 6500, ICE, 0, 0.9);
    });
    // Where it catches the light.
    for (i = 0; i < 1500; i++) { k = c.rnd(); var s = i % 2 ? 1 : -1, y = 0.30 + 0.5 * k, a = (i % 3 ? 2.25 : 0.95) + (c.rnd() - 0.5) * 0.10 * Math.sin(k * PI), w = girth(y) * BULB; c.dot([Math.cos(a) * w, s * y * WAIST, Math.sin(a) * w], null, ICE, 0.55 * Math.sin(k * PI), 0.07); }
  }
  function buildStand(c) {
    var i, WOOD = rgb('C9782E'), EDGE = rgb('FFD08A');
    [1, -1].forEach(function (s) {
      var y = s * (WAIST + 0.45);
      c.skin(K.loft([[y - 0.5, 0, 0, 0.1, 0.1], [y - 0.48, 0, 0, 6.0, 6.0], [y - 0.2, 0, 0, 6.35, 6.35], [y + 0.2, 0, 0, 6.35, 6.35], [y + 0.48, 0, 0, 6.0, 6.0], [y + 0.5, 0, 0, 0.1, 0.1]]), 9500, function (p, n) {
        var q = Math.hypot(p[0], p[2]), ring = q > 5.9 || Math.abs(q - 4.6) < 0.10, g = 0.5 + 0.5 * Math.sin(p[0] * 2.2 + Math.sin(p[2] * 0.9) * 2);
        return ring ? [EDGE[0], EDGE[1], EDGE[2], 0.8, 0.2] : [WOOD[0], WOOD[1], WOOD[2], 0.45 + 0.35 * g];
      });
    });
    for (i = 0; i < 4; i++) { // turned posts
      var a = PI / 4 + i * PI / 2 + 0.22, x = Math.cos(a) * 5.55, z = Math.sin(a) * 5.55;
      c.skin(function (u, v) { var b = u * 2 * PI, t = Math.abs(v * 2 - 1), w = 0.17 + 0.20 * Math.pow(0.5 + 0.5 * Math.cos(t * PI * 5), 3) + 0.10 * bell(t - 1, 0.1); return [x + Math.cos(b) * w, (v * 2 - 1) * WAIST, z + Math.sin(b) * w]; }, 1900, function () { return [WOOD[0], WOOD[1], WOOD[2], 0.95, 0.1]; });
    }
  }

  // ---- The Registan ----

  function arch(pen, x, y, w, h) { // pointed; its foot is at y
    var r = w / 2, s = h - w * 0.62;
    pen.beginPath(); pen.moveTo(x - r, y); pen.lineTo(x - r, y - s);
    pen.bezierCurveTo(x - r, y - s - w * 0.30, x - r * 0.55, y - h + w * 0.14, x, y - h);
    pen.bezierCurveTo(x + r * 0.55, y - h + w * 0.14, x + r, y - s - w * 0.30, x + r, y - s);
    pen.lineTo(x + r, y); pen.closePath();
  }
  function css(c, k) { k = k == null ? 1 : k; return 'rgb(' + c.map(function (v) { return Math.round(clamp(v * k, 0, 1) * 255); }).join() + ')'; }

  /** The front of a madrasa, painted: o.wide, o.wing (how high its wings are), o.gate and o.high (its portal), o.cells on each side, o.suns. */
  function front(o, r) {
    var S = 22, canvas = document.createElement('canvas'), w = canvas.width = Math.round(o.wide * S), h = canvas.height = Math.round(o.high * S), pen = canvas.getContext('2d', { willReadFrequently: true });
    var mid = w / 2, gate = o.gate * S, wing = o.wing * S, x, y, i, j, k;
    function tiles(x0, y0, w0, h0, size, colors) { // little stars of glaze
      for (y = y0; y < y0 + h0 - 1; y += size) for (x = x0; x < x0 + w0 - 1; x += size) {
        pen.fillStyle = css(colors[(Math.round((x - x0) / size) + Math.round((y - y0) / size)) % colors.length], 0.8 + 0.3 * r()); pen.fillRect(x, y, Math.min(size, x0 + w0 - x), Math.min(size, y0 + h0 - y));
      }
    }
    function script(x0, y0, w0, h0) { // a band of writing
      pen.fillStyle = css(LAPIS, 0.9); pen.fillRect(x0, y0, w0, h0); pen.fillStyle = '#fff1d0'; var up = h0 > w0, long = up ? h0 : w0, high = up ? w0 : h0;
      for (i = 0.3 * high; i < long - 0.3 * high; i += high * 0.42) { var t = (0.25 + 0.5 * r()) * high, a = high * (0.15 + 0.2 * r()); if (up) pen.fillRect(x0 + a, y0 + i, t, high * 0.17); else pen.fillRect(x0 + i, y0 + a, high * 0.17, t); }
    }
    pen.fillStyle = css(BRICK, 0.62); pen.fillRect(0, h - wing, w, wing);
    [-1, 1].forEach(function (s) { // its cells, on two floors
      var from = s < 0 ? 0 : mid + gate / 2, long = mid - gate / 2, cell = long / o.cells, floor = (wing - 1.0 * S) / 2;
      for (i = 0; i < o.cells; i++) for (j = 0; j < 2; j++) {
        var cx = from + (i + 0.5) * cell, foot = h - j * floor - 0.15 * S, tall = floor * 0.86;
        tiles(cx - cell * 0.44, foot - tall, cell * 0.88, tall, 0.32 * S, [TILE, BRICK, LAPIS, BRICK]);
        pen.fillStyle = css(PALE); arch(pen, cx, foot, cell * 0.72, tall * 0.92); pen.fill();
        pen.fillStyle = '#050201'; arch(pen, cx, foot, cell * 0.52, tall * 0.80); pen.fill();
        pen.fillStyle = css(GOLD, 0.45); arch(pen, cx, foot, cell * 0.26, tall * 0.42); pen.fill();
      }
      script(from, h - wing, long, 0.85 * S);
    });
    var left = mid - gate / 2; // the portal
    pen.fillStyle = css(BRICK, 0.85); pen.fillRect(left, 0, gate, h);
    script(left + 0.25 * S, 0.3 * S, gate - 0.5 * S, 1.0 * S); script(left + 0.25 * S, 0.3 * S, 0.9 * S, h); script(left + gate - 1.15 * S, 0.3 * S, 0.9 * S, h);
    tiles(left + 1.45 * S, 1.6 * S, gate - 2.9 * S, h, 0.34 * S, [TILE, LAPIS, TILE, PALE]);
    var aw = gate * 0.66, ah = h * 0.80;
    if (o.suns) [-1, 1].forEach(function (s) { var sx = mid + s * gate * 0.25, sy = h - ah + 0.6 * S; pen.fillStyle = css([1, 0.62, 0.16]); pen.beginPath(); pen.arc(sx, sy, 0.95 * S, 0, 7); pen.fill(); for (k = 0; k < 10; k++) { pen.save(); pen.translate(sx, sy); pen.rotate(k * PI / 5); pen.fillRect(-0.1 * S, -1.5 * S, 0.2 * S, 0.5 * S); pen.restore(); } });
    pen.fillStyle = css(PALE, 1.1); arch(pen, mid, h, aw * 1.10, ah * 1.045); pen.fill();
    for (k = 0; k < 6; k++) { pen.fillStyle = k % 2 ? css(mix3(LAPIS, TILE, 0.4), 0.42 - k * 0.05) : css(BRICK, 0.34 - k * 0.04); arch(pen, mid, h, aw * (1 - k * 0.11), ah * (1 - k * 0.085)); pen.fill(); }
    pen.fillStyle = css(GOLD, 1.0); arch(pen, mid, h, aw * 0.42, ah * 0.40); pen.fill();
    pen.fillStyle = '#060301'; arch(pen, mid, h, aw * 0.33, ah * 0.35); pen.fill();
    return { w: w, h: h, px: pen.getImageData(0, 0, w, h).data, o: o, top: h - wing, left: left, right: left + gate };
  }
  /** Hangs a painted front into the cloud: `place(x, y, out)` says where its points are, `n` is its direction. */
  function hang(c, f, count, place, n) {
    var o = f.o, area = o.wide * o.wing + o.gate * (o.high - o.wing), all = Math.round(count * o.wide * o.high / area), gap = Math.sqrt(area / count), r = c.rnd;
    for (var i = 0; i < all; i++) {
      var u = (0.5 + i * 0.7548776662) % 1, v = (0.5 + i * 0.5698402910) % 1, x = Math.floor(u * f.w), y = Math.floor(v * f.h), k = (y * f.w + x) * 4, gate = x >= f.left && x < f.right;
      if (f.px[k + 3] < 99 || y < f.top && !gate) continue;
      var q = [f.px[k] / 255, f.px[k + 1] / 255, f.px[k + 2] / 255], l = Math.max(q[0], q[1], q[2]);
      c.dot(place((u - 0.5) * o.wide, (1 - v) * o.high, gate ? 1.1 : 0), n, [Math.pow(q[0], 1.4), Math.pow(q[1], 1.4), Math.pow(q[2], 1.4)], 1.5, gap, 0, l > 0.8 ? 0.15 : 0.03);
    }
  }
  function minaret(c, x, z, high, r0, n) {
    c.skin(K.loft([[0, x, z, r0 * 1.25, r0 * 1.25], [high * 0.3, x, z, r0 * 1.1, r0 * 1.1], [high * 0.86, x, z, r0 * 0.86, r0 * 0.86], [high * 0.90, x, z, r0 * 0.95, r0 * 0.95], [high * 0.955, x, z, r0 * 1.32, r0 * 1.32], [high * 0.985, x, z, r0 * 1.34, r0 * 1.34], [high, x, z, r0 * 0.1, r0 * 0.1]]), n, function (p, m, u, v) {
      var t = p[1] / r0, d = Math.sin(t * 2.0 + u * 2 * PI * 3) * Math.sin(t * 2.0 - u * 2 * PI * 3), k = d > 0.45 ? TILE : d < -0.72 ? LAPIS : [1, 0.76, 0.48];
      if (Math.abs(v - 0.60) < 0.025 || v > 0.72 && v < 0.78) k = mix3(LAPIS, [1, 0.95, 0.8], c.rnd() < 0.35 ? 1 : 0);
      return [k[0], k[1], k[2], 1.05, 0.05];
    });
  }
  function dome(c, x, y, z, r0, drum, n) {
    c.skin(function (u, v) { // ribbed, a little wider than its drum, with a point
      var a = u * 2 * PI, t = v * 1.5, w = t < 0.5 ? 1 + 0.09 * Math.sin(t / 0.5 * PI * 0.8) : 1.053 * Math.pow(Math.sqrt(Math.max(0, 1 - Math.pow((t - 0.5) / 1.0, 2))), 1.1);
      w *= r0 * (1 + 0.035 * Math.cos(a * 22)); return [x + Math.cos(a) * w, y + drum + t * r0, z + Math.sin(a) * w];
    }, n, function (p, m, u) { var k = 0.62 + 0.55 * Math.pow(0.5 + 0.5 * Math.cos(u * 2 * PI * 22), 1.5); return [TILE[0] * 0.9, TILE[1] * 1.12, TILE[2] * 1.12, k, 0.12]; });
    c.skin(K.loft([[y - 1, x, z, r0 * 0.93, r0 * 0.93], [y + drum * 0.5, x, z, r0 * 0.93, r0 * 0.93], [y + drum, x, z, r0 * 0.96, r0 * 0.96]]), Math.round(n * 0.4), function (p, m, u, v) { var k = Math.abs(v - 0.66) < 0.16 ? (c.rnd() < 0.35 ? [1, 0.95, 0.8] : LAPIS) : BRICK; return [k[0], k[1], k[2], 0.9]; });
    c.line([[x, y + drum + r0 * 1.45, z], [x, y + drum + r0 * 1.95, z]], 40, GOLD, 1.6, 0.16, 0.05, 0.4);
  }
  function* buildTown(c) {
    var r = c.rnd;
    hang(c, front({ wide: 34, wing: 9.4, gate: 12, high: 17, cells: 4 }, r), 15000, function (x, y, out) { return [x, y, BACK + out]; }, [0, 0, 1]); yield;
    dome(c, -9.5, 9.0, BACK - 6, 4.3, 2.8, 3600); minaret(c, -17.6, BACK, 13.5, 0.95, 1500); minaret(c, 17.6, BACK, 13.5, 0.95, 1500); yield;
    for (var s = -1; s < 2; s += 2) {
      var f = front({ wide: 36, wing: 10.5, gate: 15, high: 20.5, cells: 3, suns: s > 0 }, r), zm = -23;
      hang(c, f, 17000, function (x, y, out) { return [s * (SIDE - out), y, zm + x]; }, [-s, 0, 0]); yield;
      c.side([s > 0 ? SIDE : -SIDE - 7, 0, zm + 18], [7, 0, 0], [0, 10.5, 0], 1500, function () { return [BRICK[0], BRICK[1], BRICK[2], 0.55]; }); // the end one sees
      c.side([s * SIDE - 1.1, 10.5, zm + 7.5], [2.2, 0, 0], [0, 10, 0], 420, function () { return [BRICK[0], BRICK[1], BRICK[2], 0.6]; });
      dome(c, s * (SIDE + 5.5), 10.2, zm + 12, 3.5, 3.0, 2800); if (s > 0) dome(c, s * (SIDE + 5.5), 10.2, zm - 12, 3.5, 3.0, 2400);
      minaret(c, s * (SIDE + 0.3), zm + 19, 21.5, 1.35, 3600); minaret(c, s * (SIDE + 0.3), zm - 19, 21.5, 1.35, 2600); yield;
    }
  }

  // ---- The caravan ----

  var HIPS = [[0.62, 1.34, 0.20], [0.62, 1.34, -0.20], [-0.66, 1.36, 0.20], [-0.66, 1.36, -0.20]];
  function egg(m, s) { var f = function (u, v) { var a = u * 2 * PI, b = (v - 0.5) * PI; return [m[0] + Math.cos(a) * Math.cos(b) * s[0], m[1] + Math.sin(b) * s[1], m[2] + Math.sin(a) * Math.cos(b) * s[2]]; }; f.mid = m; return f; }
  /** Walking towards +x, its back about two units high. */
  function buildCamel(c) {
    var FUR = rgb('B8763A'), RUG = rgb('D8402E'), i; function fur() { return [FUR[0], FUR[1], FUR[2], 0.8 + 0.3 * c.rnd()]; }
    c.skin(egg([0, 1.55, 0], [1.02, 0.44, 0.40]), 1500, function (p) { return Math.abs(p[0]) < 0.42 && p[1] > 1.45 ? [RUG[0], RUG[1], RUG[2], Math.abs(p[0]) > 0.34 ? 1.6 : 0.9] : fur(); });
    c.skin(egg([0.42, 2.02, 0], [0.27, 0.36, 0.20]), 420, fur); c.skin(egg([-0.42, 2.02, 0], [0.29, 0.36, 0.20]), 420, fur);
    c.skin(K.tube([[0.85, 1.55, 0], [1.50, 1.20, 0], [1.56, 2.30, 0]], 0.25, 0.12), 620, fur);
    c.skin(egg([1.76, 2.34, 0], [0.29, 0.13, 0.12]), 260, fur);
    c.skin(K.tube([[-1.0, 1.6, 0], [-1.2, 1.4, 0], [-1.18, 1.0, 0]], 0.05, 0.04), 60, fur);
    for (i = 0; i < 4; i++) { c.skin(K.round(0, 0.17, 0.085, 0.66), 260, fur, 1 + i); c.skin(K.round(0, 0.085, 0.07, 0.62), 200, fur, 5 + i); }
  }
  function buildRider(c) {
    var ROBE = rgb('3B66C8'), WHITE = rgb('FFF0D8');
    c.skin(K.loft([[1.62, 0, 0, 0.44, 0.48], [1.95, 0, 0, 0.30, 0.40], [2.35, 0, 0, 0.20, 0.27], [2.72, 0, 0, 0.17, 0.25], [2.86, 0, 0, 0.07, 0.09]]), 620, ROBE);
    c.skin(egg([0.02, 3.02, 0], [0.13, 0.15, 0.13]), 120, rgb('B87850')); c.skin(egg([0, 3.13, 0], [0.19, 0.12, 0.19]), 190, WHITE);
  }
  function buildLoad(c) { [1, -1].forEach(function (s) { c.skin(egg([0, 1.62, s * 0.52], [0.46, 0.40, 0.22]), 420, function (p) { return Math.abs(p[1] - 1.62) < 0.06 ? [1, 0.8, 0.4, 1.3] : [0.62, 0.30, 0.50, 0.9]; }); }); }
  /** Bones of a camel that has gone `far`. */
  function stride(far) {
    var m = []; for (var i = 0; i < 16; i++) m.push(M.SAME);
    HIPS.forEach(function (h, i) {
      var a = far * 1.9 + [0, PI, PI * 0.5, PI * 1.5][i], up = 0.34 * Math.sin(a), bend = -0.55 * Math.max(0, Math.cos(a)), leg = times(move(h), turnZ(up));
      m[1 + i] = leg; m[5 + i] = chain(leg, move([0, -0.66, 0]), turnZ(bend));
    });
    return m;
  }

  // ---- The two of them ----

  var LARGER = new Float32Array([1.34, 0, 0, 0, 0, 1.34, 0, 0, 0, 0, 1.34, 0, 0, 0, 0, 1]), APART = 0.40;
  /** Face to face in a waltz: both look towards their own +x. */
  function poseWaltz(t) {
    var beat = t * 2 * PI / 2.1, up = 0.018 * Math.sin(beat * 1.5) + 0.01, sway = 0.07 * Math.sin(beat * 0.5), step = Math.sin(beat);
    function still(at, to, back, bend) { return { rest: [0, 0, 0], at: at, to: to, back: back, bend: bend, mix: 1 }; }
    function foot(s) { var a = beat + (s > 0 ? 0 : PI); return { at: [0.13 * Math.sin(a), 0.085 + 0.055 * Math.max(0, Math.cos(a)), s * 0.10], bend: [1, 0, 0], turn: -0.25 * Math.max(0, Math.cos(a)) }; }
    return [K.pose({
      hips: [0.01 * step, 0.965 + up, 0], lean: -0.03, neck: 0.60, long: [0.28, 0.25], shoulder: [0.425, 0.183], tilt: 0.06 + sway * 0.6, nod: 0.10,
      hands: [still([APART + 0.02, 1.13 + up, 0.20], [0.7, 0, -0.8], [0.4, 0.2, 1], [-0.1, -0.5, 1]), still([APART / 2, 1.43 + up, -0.56], [0.3, 0.5, -0.8], [-0.6, 0.4, -0.3], [-0.2, -0.9, -0.5])],
      feet: [foot(1), foot(-1)]
    }), K.pose({
      hips: [-0.01 * step, 0.915 + up, 0], lean: -0.10, neck: 0.575, long: [0.255, 0.235], shoulder: [0.405, 0.132], tilt: 0.16 - sway, nod: 0.02, sway: 0.10 * Math.sin(beat * 0.5 + 0.8),
      hands: [still([APART / 2, 1.43 + up, 0.56], [0.3, 0.5, 0.8], [-0.6, 0.4, 0.3], [-0.2, -0.9, 0.5]), still([APART + 0.02, 1.40 + up, -0.20], [0.9, 0.1, 0.3], [0, 1, 0], [-0.1, -0.5, -1])]
    })];
  }

  /** A place on a round heart, or now and then in it. */
  function heart(r) {
    for (;;) {
      var a = r() * 2 * PI, z = 2 * r() - 1, q = Math.sqrt(1 - z * z), d = [Math.cos(a) * q, Math.sin(a) * q, z], lo = 0, hi = 1.6;
      for (var i = 0; i < 16; i++) { var m = (lo + hi) / 2, x = d[0] * m, y = d[1] * m, w = d[2] * m, k = x * x + 2.25 * w * w + y * y - 1; if (k * k * k - x * x * y * y * y - 0.1125 * w * w * y * y * y < 0) lo = m; else hi = m; }
      if (r() * 1.9 > lo * lo) continue;
      if (r() < 0.25) lo *= Math.cbrt(r());
      return mul(d, lo / 1.14);
    }
  }

  // ---- The scene ----

  function Sands(options) { Scene.call(this, options); this.turned = 0; }
  Sands.prototype = Object.create(Scene.prototype);

  Sands.prototype.steps = function* () {
    var gl = this.gl, me = this, o = this.options, c, i, j, r = Random(31);
    this.half = gl.getExtension('EXT_color_buffer_float') || gl.getExtension('EXT_color_buffer_half_float');
    gl.getExtension('OES_texture_float_linear');
    var P = { dust: [G.VS_DUST, G.FS_DUST], solid: [G.VS_DUST, G.FS_SOLID], fill: [VS_FILL, G.FS_DUST], desert: [VS_DESERT, G.FS_DUST], ground: [VS_DESERT, FS_PLAIN], town: [VS_TOWN, G.FS_DUST], walls: [VS_TOWN, G.FS_SOLID], telling: [VS_TELL, G.FS_DUST], gust: [VS_GUST, G.FS_DUST], number: [G.VS_NUMBER, G.FS_DUST], glow: [G.VS_GLOW, G.FS_GLOW], sky: [G.VS_FLAT, G.FS_SKY], veil: [G.VS_FLAT, G.FS_VEIL], blur: [G.VS_FLAT, G.FS_BLUR], show: [G.VS_FLAT, G.FS_SHOW] };
    Object.keys(P).forEach(function (k) { me[k] = me.program(P[k][0], P[k][1]); });
    this.quad = this.load(new Float32Array([-0.5, -0.5, 0.5, -0.5, -0.5, 0.5, 0.5, 0.5]), [2]);
    function make(seed, build) { var c = new Cloud(seed); build(c); return me.cloud(c); }
    function chance(n, sizes) { var all = sizes.reduce(function (a, b) { return a + b; }), d = new Float32Array(n * all); for (var i = 0; i < d.length; i++) d[i] = r(); return me.load(d, sizes); }
    this.glass = make(1, buildGlass); yield;
    this.stand = make(2, buildStand); yield;
    this.sand = chance(52000, [4, 4]); yield;
    this.air = chance(9000, [4]);
    this.floor = make(3, function (c) { for (i = 0; i < 9000; i++) { var a = c.rnd() * 2 * PI, q = 15 * Math.pow(c.rnd(), 0.75); c.dot([Math.cos(a) * q, -WAIST - 0.95 - 0.25 * c.rnd(), Math.sin(a) * q], null, mix3(GOLD, PALE, c.rnd() * 0.6), 0.75 * Math.exp(-q * q / 70) * (0.4 + c.rnd()), 0.075, 0, 0.3); } });
    this.stars = make(4, function (c) {
      for (i = 0; i < 2600; i++) { var a = c.rnd() * 2 * PI, b = Math.asin(Math.pow(c.rnd(), 1.2) * 1.5 - 0.5), k = Math.pow(c.rnd(), 3); c.dot([Math.cos(a) * Math.cos(b) * 900, Math.sin(b) * 900, Math.sin(a) * Math.cos(b) * 900], null, mix3([0.80, 0.84, 1], [1, 0.86, 0.62], c.rnd()), 0.25 + 1.1 * k, 1.8 + 3 * k, 0, 0.3); }
    });
    for (var wait = this.compiled(); !wait.next().done;) yield;
    this.covered = true; yield;

    // The ground: a fan of grains, and the same as a dark cloth under them, which hides what is behind a dune.
    var n = 104000, d = new Float32Array(n * 6);
    for (i = 0; i < n; i++) { var far = 6 * Math.pow(FAR / 6, Math.pow((i + r()) / n, 1.12)); d.set([(r() - 0.5) * 2, far, r(), r(), r(), r()], i * 6); }
    this.dunes = this.load(d, [2, 4]); yield;
    var A = 120, B = 190, v = new Float32Array((A + 1) * (B + 1) * 6), e = new Uint32Array(A * B * 6), k = 0;
    for (j = 0; j <= B; j++) for (i = 0; i <= A; i++) v.set([(i / A - 0.5) * 2.06, 4 * Math.pow(FAR / 4, j / B), 0, 0, 0.5, 0.5], (j * (A + 1) + i) * 6);
    for (j = 0; j < B; j++) for (i = 0; i < A; i++) { var q = j * (A + 1) + i; e.set([q, q + 1, q + A + 1, q + 1, q + A + 2, q + A + 1], k); k += 6; }
    this.cloth = this.load(v, [2, 4]); gl.bindVertexArray(this.cloth.vao); gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, e, gl.STATIC_DRAW); gl.bindVertexArray(null); this.cloth.many = e.length; yield;
    this.sun = make(5, function (c) { for (i = 0; i < 9000; i++) { var a = i * 2.399963, q = Math.sqrt((i + 0.5) / 9000); c.dot([Math.cos(a) * q, Math.sin(a) * q, 0], null, mix3([1, 0.62, 0.22], [1, 0.80, 0.42], c.rnd() * 0.6 + 0.4 * Math.sin(a) * q), 0.65 + 0.5 * c.rnd(), 0.022, 0, 0.05); } });
    this.camel = make(6, buildCamel); this.rider = make(7, buildRider); this.pack = make(8, buildLoad); yield;
    c = new Cloud(9); for (var more = buildTown(c); !more.next().done;) yield;
    this.place = this.cloud(c); yield;
    this.man = make(10, K.buildMan); yield;
    this.girl = make(11, K.buildGirl); yield;

    // Her name, and the heart.
    var spots = K.letters(o.name, Math.round(GRAINS * 0.78), 6.6, 3.0, r), at = spots.at, all = new Float32Array(GRAINS * 10);
    for (i = at.length - 1; i > 0; i--) { j = Math.floor(r() * (i + 1)); var x = at[i]; at[i] = at[j]; at[j] = x; }
    for (i = 0; i < GRAINS; i++) {
      var p = at[i % at.length] || [0, 0], again = i >= at.length ? spots.gap : 0, h = heart(r);
      all.set([p[0] + (r() - 0.5) * again, p[1] + (r() - 0.5) * again, (r() - 0.5) * 0.08, h[0], h[1], h[2], r(), r(), r(), (i + 0.5) / GRAINS], i * 10);
    }
    this.grains = this.load(all, [3, 3, 4]); this.grainGap = clamp(spots.gap, 0.02, 0.07); yield;
    for (i = 0; i < 6; i++) { this.draw([1, 4, 9, 13, 21, YES + 3][i], 0, true); yield; } // so that the graphics card loads it all now
    this.ready = true;
  };

  // Time; where the eye is; yaw and pitch; how far up the picture is moved.
  var LAND = [
    [2.4, 0, 66, 100, 0.10, 0.66, 0.00],
    [4.5, 0, 8.6, 80, 0.00, 0.03, -0.10],
    [7.2, 0, 7.6, 76, 0.00, 0.01, -0.12],
    [10.4, 0, 6.6, 74, 0.00, 0.00, -0.24],
    [CHORUS, 0, 6.0, 74, 0.00, 0.00, -0.42],
    [17.2, 0, 6.0, 69, 0.00, 0.00, -0.42],
    [19.8, 0, 6.6, 55, 0.00, 0.06, -0.06],
    [30, 1.6, 5.4, 51, 0.045, 0.05, -0.06]
  ];
  /** The camera: in front of the glass, or in the desert. */
  Sands.prototype.look = function (T, yes, time, aspect, land) {
    var tall = aspect < 1 ? 0.62 : 0.44, wide = tall * aspect, eye, yaw, pitch, shift;
    if (land) {
      if (!this.path) { var when = LAND.map(function (v) { return v[0]; }); this.path = [1, 2, 3, 4, 5, 6].map(function (k) { return K.curve(when, LAND.map(function (v) { return v[k]; })); }); }
      var t = clamp(T, LAND[0][0], STAY), p = this.path.map(function (f) { return f(t); }), up = Math.max(0, yes);
      eye = [p[0], p[1] + 30 * up * up, p[2]]; yaw = p[3] + 0.018 * Math.sin(time * 0.23); pitch = p[4] + 0.006 * Math.sin(time * 0.31) - 0.5 * up * up; shift = p[5];
      if (aspect > 1) shift *= 0.75;
      this.far = mix(75, 27, smooth(T, 17.2, 19.8)); this.lens = 0.03;
    } else {
      // All of the glass; then closer and closer to what runs out of it.
      var in_ = yes >= 0 ? 0 : smooth(T, 1.5, DIVE + 0.15), room = yes >= 0 ? [24, 61, 6.6] : [17, 31, -1.2];
      this.far = mix(Math.max(room[0] / 2 / wide, room[1] / 2 / tall), 2.6, in_ * in_);
      yaw = 0.10 * Math.sin(time * 0.27); pitch = 0.10 * (1 - in_); shift = 0;
      var aim = [0, mix(room[2], -3.5, in_), 0], f0 = [-Math.sin(yaw) * Math.cos(pitch), -Math.sin(pitch), -Math.cos(yaw) * Math.cos(pitch)];
      eye = add(aim, mul(f0, -this.far)); this.lens = 0.05;
    }
    var f = [-Math.sin(yaw) * Math.cos(pitch), -Math.sin(pitch), -Math.cos(yaw) * Math.cos(pitch)], r = [Math.cos(yaw), 0, -Math.sin(yaw)], u = M.cross(r, f);
    var view = new Float32Array([r[0], u[0], -f[0], 0, r[1], u[1], -f[1], 0, r[2], u[2], -f[2], 0, -M.dot(r, eye), -M.dot(u, eye), M.dot(f, eye), 1]), n = land ? 0.6 : 0.2, z = 1600;
    this.shift = shift += this.raise;
    this.view = times(new Float32Array([1 / wide, 0, 0, 0, 0, 1 / tall, 0, 0, 0, -shift, (z + n) / (n - z), -1, 0, 0, 2 * z * n / (n - z), 0]), view);
    this.eye = eye; this.right = r; this.up = u; this.to = f; this.tan = [wide, tall]; this.at = add(eye, mul(f, this.far)); this.px = this.h / 2 / tall;
  };

  Sands.prototype.draw = function (t, time, unseen) {
    var gl = this.gl, canvas = this.canvas, dpr = Math.min(window.devicePixelRatio || 1, 2) * this.fine, o = this.options, a, me = this;
    var w = Math.max(2, Math.round((canvas.clientWidth || 390) * dpr)), h = Math.max(2, Math.round((canvas.clientHeight || 780) * dpr));
    if (unseen) { w = 64; h = 128; }
    if (canvas.width !== w || canvas.height !== h) { canvas.width = w; canvas.height = h; }
    this.room(w, h);
    this.time = time; this.least = Math.max(1.6, 1.15 * Math.min(w / 390, h / 780));
    this.raise = (this.mood || {}).raise || 0;
    var yes = t >= YES ? t - YES : -1, T = yes >= 0 ? STAY : Math.max(0, t), land = yes >= 0 ? yes < RISE : T > DIVE;
    this.look(T, yes, time, w / h, land);

    var night = smooth(T, 6.6, 11.5), build = smooth(T, CITY, CITY + 4.0), waltz = smooth(T, WALTZ - 0.4, WALTZ + 1.6);
    gl.bindFramebuffer(gl.FRAMEBUFFER, this.pictures[0].f); gl.viewport(0, 0, w, h);
    gl.disable(gl.BLEND); gl.disable(gl.DEPTH_TEST); gl.depthMask(true); gl.clear(gl.DEPTH_BUFFER_BIT);
    a = this.use(this.sky);
    gl.uniform3fv(a.uTo, this.to); gl.uniform2fv(a.uTan, this.tan); gl.uniform1f(a.uShift, this.shift); gl.uniform1f(a.uOpen, land ? 1 : 0); gl.uniform1f(a.uMidY, 0.05);
    if (land) {
      gl.uniform3fv(a.uTop, mix3([0.045, 0.016, 0.022], [0.006, 0.006, 0.020], night)); gl.uniform3fv(a.uLow, mix3([0.33, 0.145, 0.040], [0.040, 0.020, 0.032], night));
      gl.uniform3fv(a.uGround, mix3([0.10, 0.04, 0.012], [0.012, 0.006, 0.004], night)); gl.uniform3fv(a.uWarm, mix3([0.52, 0.25, 0.055], [0.11, 0.045, 0.014], night));
    } else { gl.uniform3f(a.uTop, 0.010, 0.006, 0.008); gl.uniform3f(a.uLow, 0.075, 0.032, 0.010); gl.uniform3f(a.uGround, 0, 0, 0); gl.uniform3f(a.uWarm, 0, 0, 0); }
    gl.bindVertexArray(this.quad.vao); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
    gl.enable(gl.DEPTH_TEST); gl.depthFunc(gl.LEQUAL); gl.enable(gl.BLEND); gl.blendFunc(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA);
    if (land) this.drawLand(T, time, night, build, waltz); else this.drawGlass(T, yes, time, t < 0);

    if (yes >= 0 || T > CHORUS - 2.2) {
      a = this.use(this.telling);
      // The name hangs in the sky, straight in front of the eye.
      var far = 62, mid = add(add(this.eye, mul(this.to, far)), mul(this.up, far * this.tan[1] * (0.46 - this.shift))), s = far * Math.min(this.tan[0] / 3.9, this.tan[1] * 0.115), r = this.right, u = this.up, f = this.to;
      gl.uniformMatrix4fv(a.uPlane, false, new Float32Array([r[0] * s, r[1] * s, r[2] * s, 0, u[0] * s, u[1] * s, u[2] * s, 0, -f[0] * s, -f[1] * s, -f[2] * s, 0, mid[0], mid[1], mid[2], 1]));
      var beat = 1 + 0.045 * Math.pow(Math.max(0, Math.sin(time * 4.2)), 6) * smooth(yes, 4, 5), H = 6.6 * beat;
      gl.uniformMatrix4fv(a.uHeart, false, chain(move([0, 20.0, 0]), turnY(0.35 * Math.sin(time * 0.6)), new Float32Array([H, 0, 0, 0, 0, H, 0, 0, 0, 0, H, 0, 0, 0, 0, 1])));
      gl.uniform3f(a.uFrom, 0, WAIST + 0.9, 0); gl.uniform3fv(a.uMid, DANCE); gl.uniform1f(a.uT, T - CHORUS + 2.2); gl.uniform1f(a.uFall, T - WALTZ + 0.9); gl.uniform1f(a.uYes, land ? -1 : yes < 0 ? -1 : Math.max(0, yes - RISE - 1.1));
      gl.uniform1f(a.uShow, 1); gl.uniform1f(a.uSize, this.grainGap * s * this.px / far * 1.15);
      gl.bindVertexArray(this.grains.vao); gl.drawArrays(gl.POINTS, 0, this.grains.count);
    }

    // The wind that carries one over.
    var over = Math.max(bell(T - DIVE, 0.62), yes >= 0 ? bell(yes - RISE, 0.55) : 0), wind = Math.max(1.0 * over, land ? 0.30 * bell(T - 9.2, 1.9) + 0.05 : 0.04);
    a = this.use(this.gust); gl.uniform3fv(a.uFlow, [time * 1.5 + 22 * smooth(T, CITY, 12), yes >= 0 ? 34 * yes : -24 * Math.max(0, T - 1.2) * (T < 6 ? 1 : 0) + time * 0.3, time * 0.7]); gl.uniform3f(a.uBox, 10, 15, 12); gl.uniform1f(a.uShow, wind * 2.2);
    gl.bindVertexArray(this.air.vao); gl.drawArrays(gl.POINTS, 0, Math.floor(this.air.count * clamp(0.12 + wind * 1.4, 0, 1)));

    gl.disable(gl.DEPTH_TEST);
    var dim = this.dim == null ? 1 : this.dim;
    if (dim < 0.995) { a = this.use(this.veil); gl.blendFunc(gl.ZERO, gl.SRC_COLOR); gl.uniform3f(a.uC, dim, dim, dim); gl.bindVertexArray(this.quad.vao); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4); gl.blendFunc(gl.ONE, gl.ONE); }
    this.inFront(0.42, 0.105);
    this.finish(0.13 * over * over + (T > CHORUS && yes < 0 ? 0.55 * Math.exp(-(T - CHORUS) * 3.2) : 0));
  };

  Sands.prototype.drawGlass = function (T, yes, time, cover) {
    var gl = this.gl, a, me = this;
    // Most of it has run through already. It is turned over, and all of it can begin again.
    var turn = yes >= 0 ? 0 : smooth(T, 0.10, TURNED), half = PI * turn, model = chain(turnZ(half), turnY(yes >= 0 ? 0.3 : 0)), run = Math.max(0, T - TURNED);
    var upper = yes >= 0 ? clamp(0.10 + 0.085 * (yes - RISE), 0.1, 0.55) : clamp(0.26 + 0.05 * run, 0, 1);
    if (cover) upper = 0.26 - 0.03 * Math.sin(time * 0.1);
    var heap = 0.84 * Math.pow(turn > 0.5 ? upper : 1 - upper, 0.72) * 1.1, show = yes >= 0 ? smooth(yes, RISE, RISE + 0.5) : 1;
    function wood(a) { me.light(a, [-0.5, 0.65, 0.6], [1.05, 0.80, 0.52], [0.16, 0.10, 0.06], [0.55, 0.34, 0.16]); me.paint(a, me.stand, { model: model, air: 0.5, show: show }); }
    a = this.use(this.solid); gl.uniform1f(a.uSolid, 1); wood(a);
    gl.blendFunc(gl.ONE, gl.ONE); gl.depthMask(false);
    a = this.use(this.dust); gl.uniform1f(a.uSolid, 0);
    this.paint(a, this.stars, { show: yes >= 0 ? 1.6 : 0.5 });
    wood(a);
    this.light(a, [-0.5, 0.6, 0.6], [0.10, 0.09, 0.07], [0.035, 0.030, 0.024], [0.85, 0.80, 0.70]); this.paint(a, this.glass, { model: model, air: 0.3, show: show });
    this.paint(a, this.floor, { show: show * (yes >= 0 ? 0.5 : 0.9) });
    a = this.use(this.fill); gl.uniformMatrix4fv(a.uModel, false, model); gl.uniform1f(a.uShow, show);
    gl.uniform1f(a.uUpper, upper); gl.uniform1f(a.uTop, 1 - smooth(turn, 0.42, 0.95)); gl.uniform1f(a.uHeap, heap); gl.uniform1f(a.uFlow, yes >= 0 ? -1 : turn > 0 && turn < 0.97 ? 0 : 1);
    gl.bindVertexArray(this.sand.vao); gl.drawArrays(gl.POINTS, 0, this.sand.count);
    this.shine([0, 0, 0], 20, [1, 0.55, 0.20], (0.16 + (cover ? 0.05 * Math.sin(time * 2.4) : 0)) * show);
    if (yes >= 0) this.shine([0, 20.4, -2], 15, [1, 0.32, 0.16], 0.42 * smooth(yes, 2.4, 5));
  };

  Sands.prototype.drawLand = function (T, time, night, build, waltz) {
    var gl = this.gl, a, me = this, i, two = null;
    var key = unit(mix3([-0.62, 0.34, -0.55], [-0.35, 0.75, 0.55], night)), keyC = mix3([1.55, 1.02, 0.50], [0.46, 0.34, 0.24], night), fill = mix3([0.13, 0.072, 0.036], [0.095, 0.060, 0.042], night);
    function ground(a) {
      gl.uniform1f(a.uFlat, smooth(build, 0, 0.55)); gl.uniform3fv(a.uKey, key); gl.uniform3fv(a.uKeyC, keyC); gl.uniform3fv(a.uFill, fill); gl.uniform3f(a.uPool, 0.62 * waltz, 0.50 * smooth(build, 0.5, 1), 0);
      gl.uniform1f(a.uWide, me.tan[0] * 1.35 + 0.05); gl.uniform1f(a.uShow, 1); gl.uniform1f(a.uWind, 4 * bell(T - 9, 1.6));
    }
    function town(a) { if (build <= 0) return; me.light(a, [0.10, 0.25, 0.95], mix3([0.55, 0.42, 0.28], [0.80, 0.66, 0.50], night), [0.82, 0.70, 0.56], [0.25, 0.20, 0.14]); gl.uniform1f(a.uBuild, build); gl.uniform1f(a.uShow, 1); gl.bindVertexArray(me.place.vao); gl.drawArrays(gl.POINTS, 0, me.place.count); }
    // They go on into the blowing sand.
    var gone = 1 - smooth(T, CITY + 0.4, CITY + 2.0), train = [];
    if (gone > 0) for (i = 0; i < 5; i++) { var far = (T - 3) * 1.5, x = 9.5 - i * 5.3 + far, z = TRAIL - 4 * Math.sin(x * 0.045 + 0.6), e = 0.8, y = duneAt(x, z, smooth(build, 0, 0.55)), tilt = Math.atan2(duneAt(x + e, z, 0) - duneAt(x - e, z, 0), 2 * e), m = chain(move([x, y - 0.05, z], 1.75), turnZ(tilt * 0.8)); train.push([m, stride(far / 1.75 + i * 1.3).map(function (b) { return times(m, b); })]); }
    function caravan(a, solid) {
      me.light(a, [0.25, 0.25, -0.93], [0.9, 0.5, 0.2], solid ? [0.05, 0.02, 0.01] : [0.07, 0.035, 0.018], [1.25, 0.62, 0.22]);
      train.forEach(function (c, i) { me.paint(a, me.camel, { bones: c[1], show: gone, air: 0.15 }); me.paint(a, i % 2 ? me.pack : me.rider, { model: c[0], show: gone, air: 0.15 }); });
    }
    if (waltz > 0) {
      var spin = -time * 1.15, S = LARGE * smooth(waltz, 0, 0.8), mid = chain(move([DANCE[0] + 0.5 * Math.sin(time * 0.5), 0, DANCE[2] + 0.4 * Math.cos(time * 0.5)]), turnY(spin), move([0, 0, 0], S));
      two = poseWaltz(time).map(function (bones, k) { var at = k ? chain(mid, move([APART / 2, 0, 0]), turnY(PI)) : times(mid, move([-APART / 2, 0, 0])); return bones.map(function (m, i) { return times(at, i === K.SKULL ? times(m, LARGER) : m); }); });
    }
    function people(a) { if (!two) return; me.light(a, [-0.4, 0.5, 0.75], [1.7, 1.45, 1.20], [0.95, 0.80, 0.74], [1.9, 1.4, 0.9]); me.paint(a, me.man, { bones: two[0], show: waltz, air: 0.35 }); me.paint(a, me.girl, { bones: two[1], show: waltz, air: 0.35 }); }

    a = this.use(this.ground); gl.uniform1f(a.uSolid, 1); ground(a); gl.bindVertexArray(this.cloth.vao); gl.drawElements(gl.TRIANGLES, this.cloth.many, gl.UNSIGNED_INT, 0);
    a = this.use(this.walls); gl.uniform1f(a.uSolid, 1); town(a);
    a = this.use(this.solid); gl.uniform1f(a.uSolid, 1); caravan(a, true); people(a);

    gl.blendFunc(gl.ONE, gl.ONE); gl.depthMask(false);
    var low = [SUN[0], mix(25, -58, smooth(T, 4.2, 11.6)), SUN[2]];
    a = this.use(this.dust); gl.uniform1f(a.uSolid, 0);
    this.paint(a, this.stars, { show: 0.15 + 1.5 * night });
    if (low[1] > -46) this.paint(a, this.sun, { model: move(low, 40), size: 40, bright: 1.5 });
    caravan(a); people(a);
    a = this.use(this.desert); gl.uniform1f(a.uSolid, 0); ground(a); gl.bindVertexArray(this.dunes.vao); gl.drawArrays(gl.POINTS, 0, this.dunes.count);
    a = this.use(this.town); gl.uniform1f(a.uSolid, 0); town(a);
    this.shine(low, 210, [1, 0.56, 0.20], 0.70 * (1 - night));
    if (build > 0) this.shine([0, 9, BACK + 6], 42, [1, 0.58, 0.24], 0.10 * build);
    if (two) this.shine([DANCE[0], 3, DANCE[2]], 9, [1, 0.66, 0.34], 0.13 * waltz);
  };

  window.lovePlaces.sands = {
    Scene: Sands, parts: PARTS, over: STAY, hold: 2.1, // it runs on in the glass until the desert is there
    rest: function () {}, home: function () {}, run: function () {}
  };
})();
