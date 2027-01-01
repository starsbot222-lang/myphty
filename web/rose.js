// The closing scene: a book opens, a rose under a glass bell grows out of it,
// one petal falls, and the camera runs into the flower. Its petals then float
// about for as long as one likes, until a heart closes the screen.
//
// Everything is made of the same small words as the rest of the story. They are
// written once into one large picture, and the graphics card then lays that over
// every surface, so a phone has little to do. Heights are in y, the viewer is
// towards +z, and the plate the rose stands on is about one unit in radius.
(function () {
  'use strict';

  // ---- When things happen, in seconds ----

  var OPEN = 2.5, PLATE = 3.6, STICKS = 4.0, FLAME = 5.2, STEM = 4.7, BLOOM = 7.2, BELL = 9.4;
  var DETACH = 14.0, LANDED = 17.2, HIT = 19.0;
  var STAY = 20.0; // from here on nothing more happens
  var SHUT = 1.9;  // how long the heart takes to close

  // ---- Sizes ----

  var TILE = 1.55;            // how much surface the picture of words covers
  var PAGE_W = 1.72, PAGE_D = 2.5, PAGES = 0.24, BOARD = 0.05;
  var FLOOR = 0.25;           // the top of the pages
  var PLATE_Y = FLOOR + 0.33; // the top of the plate
  var STEM_H = 1.42, BELL_R = 0.93, BELL_SIDE = 1.86, BELL_TOP = 0.92;
  var LAND = [0.16, 0.60];    // where the petal comes to lie on it
  var STICKS_AT = [[-1.42, 0.1, 1.0], [1.42, 0.16, 0.72]]; // x, z, length of the candle

  var GOLD = [0.86, 0.55, 0.20], WINE = [0.36, 0.015, 0.07], PAPER = [0.62, 0.44, 0.22];
  var WAX = [0.80, 0.50, 0.27], GREEN = [0.045, 0.31, 0.15], STALK = [0.08, 0.29, 0.12];

  // ---- Shaders ----

  var HEAD = '#version 300 es\nprecision highp float;\n';

  // What a surface hands over to be covered with words.
  var OUT = 'out vec3 vP, vN, vC; out vec2 vW, vS; out vec4 vK;\n';

  var VS_MESH = HEAD + OUT + [
    'layout(location=0) in vec3 aP; layout(location=1) in vec3 aN; layout(location=2) in vec4 aC;',
    'layout(location=3) in vec2 aW; layout(location=4) in vec3 aS; layout(location=5) in float aB;',
    'uniform mat4 uView, uModel; uniform float uBorn, uSway;',
    'void main() {',
    '  vec4 p = uModel * vec4(aP, 1.);',
    '  p.x += uSway * p.y * p.y;',
    '  vP = p.xyz; vN = mat3(uModel) * aN; vC = aC.rgb; vW = aW; vS = aS.xy;',
    '  vK = vec4(clamp((uBorn * 1.35 - aB) / .35, 0., 1.), aC.a, 0., aS.z);',
    '  gl_Position = uView * p;',
    '}'].join('\n');

  var VS_PETAL = HEAD + OUT + [
    'layout(location=0) in vec2 aQ;', // -1..1 across, 0..1 from base to tip
    'layout(location=1) in vec4 iA;', // turn, layer from the heart outwards, width, length
    'layout(location=2) in vec4 iB;', // three random numbers, whether it only comes with the burst
    'uniform mat4 uView, uModel; uniform float uOpen, uBorn, uSway, uBurst, uFloat, uFlat; uniform vec3 uEye;',
    'vec3 petal(vec2 q) {',
    '  float L = iA.y, u = q.x, v = q.y * (1. - .34 * pow(abs(q.x), 2.4));',
    // The outer ones open first.
    '  float o = smoothstep(0., 1., clamp(uOpen * 1.7 - (1. - L) * .7, 0., 1.));',
    '  float r = .012 + .03 * L, y = -.05 * L, h = iA.w * v / 8.;',
    '  for (int i = 0; i < 8; i++) {',
    '    float s = (float(i) + .5) / 8. * v;',
    '    float bud = mix(1.25, -.30, smoothstep(0., .62, s));',
    '    float full = mix(1.42, mix(-.16, .62, L), smoothstep(0., .50, s)) + smoothstep(.55, 1., s) * L * (1.05 + .7 * iB.x);',
    '    float a = mix(bud, full, o);',
    '    r += sin(a) * h; y += cos(a) * h;',
    '  }',
    '  float w = iA.z * mix(.30, 1., smoothstep(0., .55, v)) * (1. - .16 * smoothstep(.7, 1., v));',
    '  float turn = iA.x + u * min(w / max(r, .055), 2.7);',
    // One side of each lies over its neighbour.
    '  r *= 1. + .13 * u * (1. - .5 * L);',
    '  float edge = v * v * v * mix(.35, 1., o) * L;',
    '  y += edge * (.045 * sin(u * 4.6 + iB.y * 6.) + .02 * sin(u * 9. + iB.z * 6.));',
    '  r += edge * .035 * sin(u * 5.3 + iB.z * 6.);',
    '  vec3 p = vec3(sin(turn) * r, y, cos(turn) * r);',
    // Those that have come off are like spoons.
    '  float loose = max(uFlat, .92 * smoothstep(0., .45, uBurst));',
    '  if (loose > 0.) {',
    '    v = q.y; float x = u * iA.z * 1.2 * mix(.24, 1., smoothstep(0., .60, v)) * sqrt(max(0., 1. - pow(max(0., v - .5) / .5, 2.6))), far = v * iA.w * .95;',
    '    vec3 f = vec3(x, .95 * x * x + .55 * (v - .45) * (v - .45) * iA.w + .02 * sin(u * 5. + iB.y * 6.) * v * v - .10 * pow(v, 6.) * iA.w, far + .06);',
    '    float c = cos(iA.x), z = sin(iA.x);',
    '    p = mix(p, vec3(f.x * c + f.z * z, f.y, f.z * c - f.x * z), loose);',
    '  }',
    '  return p;',
    '}',
    'mat3 about(vec3 k, float a) {',
    '  float c = cos(a), s = sin(a), d = 1. - c;',
    '  return mat3(c + k.x*k.x*d, k.x*k.y*d + k.z*s, k.x*k.z*d - k.y*s, k.x*k.y*d - k.z*s, c + k.y*k.y*d, k.y*k.z*d + k.x*s,',
    '              k.x*k.z*d + k.y*s, k.y*k.z*d - k.x*s, c + k.z*k.z*d);',
    '}',
    'void main() {',
    '  vec3 p = petal(aQ), du = petal(aQ + vec2(.02, 0.)) - p, dv = petal(aQ + vec2(0., -.02)) - p;',
    '  vec3 n = normalize(cross(du, dv) + 1e-7);',
    '  mat3 m = mat3(uModel);',
    '  vec3 at = (uModel * vec4(p, 1.)).xyz; n = m * n;',
    '  at.x += uSway * at.y * at.y;',
    '  if (uBurst > 0.) {',
    '    vec3 mid = (uModel * vec4(petal(vec2(0., .6)), 1.)).xyz, centre = uModel[3].xyz;',
    '    vec3 away = normalize(mid - centre + (iB.xyz - .5) * .5), view = normalize(uEye - centre);',
    '    vec3 axis = normalize(iB.zxy - .5 + 1e-3);',
    '    mat3 spin = about(axis, uBurst * (2. + 3. * iB.x) * (1. - iB.w * .3) + uFloat * (.16 + .30 * iB.x));',
    '    float out_ = (1. - exp(-uBurst * 2.4)) * (.5 + 1.5 * iB.y);',
    '    vec3 from = iB.w > .5 ? centre + (iB.xyz - .5) * .3 : mid;',
    '    at = from + spin * (at - mid) * (iB.w > .5 ? min(1., uBurst * 5.) : 1.) + away * out_ * 1.25 + view * out_ * (.55 + .5 * iB.z);',
    '    at.y -= .12 * uBurst * uBurst; at.x += .15 * sin(uBurst * 2.2 + iB.x * 6.) * out_;',
    '    vec3 drift = iB.yzx * 6.28; at += (sin(uFloat * vec3(.50, .42, .36) + drift) - sin(drift)) * vec3(.10, .11, .07) * out_;',
    '    n = spin * n;',
    '  } else if (iB.w > .5) at = vec3(0., -50., 0.);',
    '  vP = at; vN = n;',
    '  float L = iA.y;',
    '  vC = mix(vec3(.30, .000, .018), vec3(.74, .012, .036), smoothstep(.1, .95, aQ.y) * (.55 + .45 * L)) * (.80 + .36 * iB.x);',
    '  vW = vec2(aQ.x * iA.z * 1.1 + iB.x * 7., -aQ.y * iA.w + iB.y * 5.) / ' + TILE.toFixed(2) + ' * 1.15;',
    '  vS = aQ; vK = vec4(uBorn, 0., 1., uBurst > 0. || uFlat > 0. ? 7. : 5.);',
    '  gl_Position = uView * vec4(at, 1.);',
    '}'].join('\n');

  var LIGHT = [
    'uniform vec3 uEye, uBack; uniform vec4 uCandle[2]; uniform float uGlow, uDay;',
    'vec3 shine(vec3 c) { c *= 1.25; return pow(clamp((c * (2.51 * c + .03)) / (c * (2.43 * c + .59) + .14), 0., 1.), vec3(.85)); }'].join('\n');

  // Covers a surface with words: bright ones, darker ones in the gaps between
  // them, and nothing at all where there is no word.
  var FS_WORDS = HEAD + LIGHT + '\n' + [
    'in vec3 vP, vN, vC; in vec2 vW, vS; in vec4 vK; out vec4 o;',
    'uniform sampler2D uWords;',
    'float heart(vec2 p) { float u = abs(p.x); return length(vec2(u, 1.25 * (.23 - p.y / .95) - sqrt(u))); }',
    'float line(float d, float w) { return 1. - smoothstep(w * .6, w, abs(d)); }',
    'void main() {',
    '  float born = vK.x, metal = vK.y, petal = vK.z, kind = vK.w;',
    '  if (born <= 0.) discard;',
    '  vec3 base = vC; float extra = 0., lift = 1.;',
    '  if (kind > .5 && kind < 1.5) {', // a ring of little circles around the plate
    '    vec2 q = vec2((fract(vS.x) - .5) * 1.18, vS.y - .5);',
    '    float d = length(q);',
    '    lift = .45 + 1.2 * line(d - .30, .13) + .7 * (1. - smoothstep(.05, .11, d));',
    '    base = mix(vec3(.30, .06, .05), base, clamp(lift - .3, 0., 1.));',
    '  } else if (kind > 1.5 && kind < 2.5) {', // a leaf: teeth along the edge, and veins
    '    float u = abs(vS.x), saw = fract(vS.y * 9. - u * .25);',
    '    if (vS.y > .14 && u > 1. - .17 * saw) discard;',
    '    float vein = line(u, .07) + .75 * line(fract(vS.y * 6.5 - u * .85) - .5, .10) * smoothstep(1., .6, u);',
    '    lift = .80 + .75 * vein; base = mix(base, vec3(.30, .62, .26), .5 * clamp(vein, 0., 1.));',
    '  } else if (kind > 2.5 && kind < 3.5) {', // the cover, with its golden ornament
    '    vec2 q = (vS - .5) * vec2(' + PAGE_W.toFixed(2) + ', ' + PAGE_D.toFixed(2) + ');',
    '    vec2 e = vec2(' + (PAGE_W / 2).toFixed(2) + ', ' + (PAGE_D / 2).toFixed(2) + ') - abs(q);',
    '    float b = min(e.x, e.y), d = length(q), a = atan(q.y, q.x);',
    '    float g = line(b - .07, .032) + line(b - .125, .014) + line(d - .60, .026) + line(d - .46, .022);',
    '    g += line(d - .53 - .045 * (abs(fract(a * 5.73) - .5) * 4. - 1.), .016);',
    '    float h = heart(q / .30);',
    '    g += line(h - 1., .10) + (1. - smoothstep(.55, .62, h));',
    '    vec2 c = abs(q) - vec2(.60, .98); float cd = length(c);',
    '    g += line(cd - .035 - .024 * mod(atan(c.y, c.x) + 3.1416, 6.2832), .012) * step(cd, .19);',
    '    g = clamp(g, 0., 1.);',
    '    base = mix(base, vec3(.98, .66, .25), g); metal = max(metal, g); lift = 1. + .35 * g;',
    '  } else if (kind > 3.5 && kind < 4.5) {', // a page: lines of writing
    '    lift = .72 + .42 * smoothstep(-.3, .5, sin(vS.y * 6.2832));',
    '  }',
    // Written on both sides of a petal, or one would see it mirrored.
    '  vec2 at = petal > .5 && dot(vN, uEye - vP) < 0. ? vec2(-vW.x, vW.y) : vW;',
    '  vec4 a = texture(uWords, at), b = texture(uWords, at * .79 + vec2(.37, .61));',
    '  float ia = a.g / max(a.r, .02), ib = b.g / max(b.r, .02);',
    '  float sa = smoothstep(ia * .86, ia * .86 + .14, born), sb = smoothstep(ib * .86, ib * .86 + .14, born);',
    '  float m1 = a.r * sa, m2 = max(b.r * sb, a.b * sa), m3 = b.b * sb;',
    '  float cover = max(m1, max(m2 * .95, m3 * .9));',
    '  float tone = m3 * .34; tone = mix(tone, .40 + .22 * ib, m2); tone = mix(tone, .78 + .62 * ia, m1);',
    // Seen from afar the words melt into one tone, which would be too dark.
    '  float fresh = (1. - smoothstep(0., .22, born - ia * .8)) * step(born, .999) * m1;',
    '  vec3 v = normalize(uEye - vP), n = normalize(vN);',
    '  float side = dot(n, v), inner = 1.;',
    '  if (side < 0.) { n = -n; side = -side; if (petal < .5 && abs(kind - 2.) > .5 && abs(kind - 4.) > .5) inner = .22; }',
    '  vec3 r = reflect(-v, n), c = vec3(0.);',
    '  vec3 key = normalize(vec3(-.35, .75, .62));',
    '  float d = max(0., dot(n, key) * .8 + .2);',
    '  vec3 day = vec3(1.02, .95, .98) * uDay;',
    '  c += base * day * (petal > .5 ? .05 + 1.25 * d * d : .12 + .95 * d);',
    '  c += base * (uBack + .12) * uGlow * (.12 + .75 * pow(max(0., dot(n, normalize(vec3(0., .25, -1.))) * .5 + .5), 2.));',
    '  float rim = pow(1. - side, 3.);',
    '  c += (petal > .5 ? vec3(.80, .10, .16) * .38 : base * .5) * rim * (.35 + uGlow) * mix(1., .4, metal);',
    '  float spec = pow(max(0., dot(r, key)), petal > .5 ? 14. : 30.);',
    '  c += (petal > .5 ? vec3(1., .42, .40) * .34 : mix(vec3(.10), base * 1.5, metal)) * spec * uDay;',
    '  if (metal > .01) {', // brass mirrors a dark room with a bright window
    '    float w = smoothstep(.15, .5, r.y) * (1. - smoothstep(.62, .95, r.y)) + .55 * smoothstep(.55, .75, abs(r.x)) * smoothstep(-.5, .1, r.y);',
    '    c = mix(c, base * (c * .4 + (.05 + 1.30 * w * w) * (.35 + .65 * uDay)), metal * .85);',
    '  }',
    '  for (int i = 0; i < 2; i++) {',
    '    vec3 l = uCandle[i].xyz - vP; float q = dot(l, l); l /= sqrt(q);',
    '    float f = uCandle[i].w / (1. + 1.7 * q), nl = dot(n, l);',
    '    float lit = max(0., nl * .75 + .25) + petal * .35 * max(0., -nl);',
    '    c += base * vec3(1., .60, .27) * f * lit * 3.4;',
    '    c += mix(vec3(.12, .07, .03), base * 2.6, metal) * f * pow(max(0., dot(r, l)), mix(12., 26., metal)) * 2.2;',
    '  }',
    '  if (petal > .5) {', // darker down between the petals, light along their rims
    '    if (kind < 6.) c *= mix(.10, 1.15, pow(smoothstep(.10, .92, vS.y), 1.35));',
    '    float e = max(smoothstep(.93, 1., vS.y), smoothstep(.95, 1., abs(vS.x)) * smoothstep(.3, .7, vS.y));',
    '    c += vec3(.85, .13, .13) * e * (.16 + .75 * d) * uDay;',
    '  }',
    '  c *= lift * inner * tone;',
    '  c += vec3(1., .72, .35) * fresh * .9;',
    '  float near = smoothstep(.10, .45, distance(uEye, vP));',
    '  o = vec4(shine(c), smoothstep(.10, .42, cover) * near);',
    '  if (o.a < .04) discard;',
    '}'].join('\n');

  // The bell: light upon its edges only, laid on in words.
  var VS_BELL = HEAD + [
    'layout(location=0) in vec2 aQ; uniform mat4 uView; out vec3 vP, vN; out vec2 vQ;',
    'void main() {',
    '  float side = ' + BELL_SIDE.toFixed(2) + ', top = ' + BELL_TOP.toFixed(2) + ', R = ' + BELL_R.toFixed(2) + ';',
    '  float t = aQ.x * aQ.y; vec3 p; vec3 n; float th = aQ.y;',
    '  float s = aQ.x, c = cos(th), z = sin(th);',
    '  if (s < .6) { p = vec3(c * R, s / .6 * side, z * R); n = vec3(c, 0., z); }',
    '  else { float a = (s - .6) / .4 * 1.5708; p = vec3(c * R * cos(a), side + top * sin(a), z * R * cos(a)); n = normalize(vec3(c * cos(a), sin(a), z * cos(a))); }',
    '  vP = p + vec3(0., ' + PLATE_Y.toFixed(3) + ', 0.); vN = n; vQ = vec2(s, th);',
    '  gl_Position = uView * vec4(vP, 1.);',
    '}'].join('\n');
  var FS_BELL = HEAD + LIGHT + '\n' + [
    'in vec3 vP, vN; in vec2 vQ; out vec4 o; uniform sampler2D uWords; uniform float uBorn, uFade;',
    'void main() {',
    '  if (vQ.x > uBorn) discard;',
    '  vec3 v = normalize(uEye - vP), n = normalize(vN); float f = 1. - abs(dot(n, v)), front = step(0., dot(n, v));',
    '  float edge = pow(f, 4.2);',
    '  vec4 a = texture(uWords, vec2(-vQ.y * ' + BELL_R.toFixed(2) + ', -vP.y) / ' + TILE.toFixed(2) + ' * 1.2);',
    '  float w = max(a.r * (.6 + .6 * a.g), a.b * .5);',
    '  float left = smoothstep(.3, -.6, n.x), high = smoothstep(.2, 1., n.y);',
    '  vec3 cool = vec3(.62, .74, 1.), tint = mix(cool, mix(vec3(1., .35, .62), uBack * 1.4 + .1, .4), smoothstep(.15, .55, sin(vP.y * 1.9 + n.x * 1.4)) * .7);',
    '  vec3 c = tint * edge * (.10 + 1.35 * w) * .95;',
    // Two windows mirrored in it, and the candles.
    '  float streak = exp(-pow((n.x + .80) / .055, 2.)) + .6 * exp(-pow((n.x - .86) / .05, 2.));',
    '  c += cool * streak * front * (.05 + .55 * w) * (.4 + .6 * high) ;',
    '  for (int i = 0; i < 2; i++) {',
    '    vec3 l = uCandle[i].xyz - vP; float q = dot(l, l);',
    '    c += vec3(1., .62, .28) * uCandle[i].w * (edge * .8 + .10 * front * smoothstep(.5, .9, abs(n.x))) * w * 2.2 / (1. + 2.2 * q);',
    '  }',
    '  c += cool * exp(-pow((n.y - .55) / .10, 2.)) * exp(-pow((n.x + .45) / .16, 2.)) * front * (.12 + .6 * w);',
    '  float rise = 1. - smoothstep(0., .035, uBorn - vQ.x); if (uBorn >= 1.) rise = 0.;',
    '  c += vec3(1., .93, .85) * rise * (.35 + .9 * w);',
    '  c += cool * exp(-vQ.x * 70.) * .35;',
    '  o = vec4(c * uFade * smoothstep(.25, 1.1, distance(uEye, vP)), 1.);',
    '}'].join('\n');

  // Writes words all over a square that can be repeated in every direction: red
  // tells where one is, green how it differs from the others, and blue where
  // there is one of a second layer.
  var VS_INK = HEAD + [
    'layout(location=0) in vec2 aQ; layout(location=1) in vec4 iP; layout(location=2) in vec4 iR; layout(location=3) in vec2 iT;',
    'out vec2 vT; flat out float vI;',
    'void main() {',
    '  float c = cos(iT.x), s = sin(iT.x); vec2 q = aQ * iP.zw; q = vec2(q.x * c - q.y * s, q.x * s + q.y * c);',
    '  vT = iR.xy + (aQ + .5) * iR.zw; vI = iT.y; gl_Position = vec4((iP.xy + q) * 2. - 1., 0., 1.);',
    '}'].join('\n');
  var FS_INK = HEAD + 'in vec2 vT; flat in float vI; out vec4 o; uniform sampler2D uAtlas;\n' +
    'void main() { vec4 a = texture(uAtlas, vT); o = vec4(a.r, a.r * vI, a.r, a.a); }';

  // Words, sparks and glows that hang in the air.
  var VS_AIR = HEAD + [
    'layout(location=0) in vec2 aQ; layout(location=1) in vec4 iP; layout(location=2) in vec4 iR; layout(location=3) in vec4 iC;',
    'layout(location=4) in float iT; uniform mat4 uView; uniform vec3 uRight, uUp; out vec2 vT, vQ; out vec4 vC; flat out float vKind;',
    'void main() {',
    '  float w = iR.z > 0. ? 2. * iR.z / iR.w : 1.; vec2 q = aQ * vec2(w, 1.) * iP.w; float c = cos(iT), s = sin(iT);',
    '  q = vec2(q.x * c - q.y * s, q.x * s + q.y * c);',
    '  vT = iR.xy + (aQ * vec2(1., -1.) + .5) * iR.zw; vQ = aQ; vC = iC; vKind = iR.z;',
    '  gl_Position = uView * vec4(iP.xyz + uRight * q.x + uUp * q.y, 1.);',
    '}'].join('\n');
  var FS_AIR = HEAD + [
    'in vec2 vT, vQ; in vec4 vC; flat in float vKind; out vec4 o; uniform sampler2D uAtlas;',
    'void main() {',
    '  float a; float d = length(vQ) * 2.;',
    '  if (vKind > 0.) a = texture(uAtlas, vT).r;',
    '  else if (vKind > -1.5) { a = max(0., 1. - d); a = a * a * (.35 + .65 * a * a); }', // a glow
    '  else { vec2 q = abs(vQ) * 2.; a = max(0., 1. - d) * (.05 / (q.x + .03) * max(0., 1. - q.y) + .05 / (q.y + .03) * max(0., 1. - q.x)); }', // a spark
    '  o = vec4(vC.rgb * a * vC.a, 1.);',
    '}'].join('\n');

  var VS_FLAME = HEAD + [
    'layout(location=0) in vec2 aQ; uniform mat4 uView; uniform vec3 uRight, uAt; uniform float uSize; out vec2 vQ;',
    'void main() { vQ = vec2(aQ.x * 2., aQ.y + .5); gl_Position = uView * vec4(uAt + (uRight * aQ.x * .62 + vec3(0., 1., 0.) * (aQ.y + .42)) * uSize, 1.); }'].join('\n');
  var FS_FLAME = HEAD + [
    'in vec2 vQ; out vec4 o; uniform float uTime, uSeed;',
    'void main() {',
    '  float y = vQ.y, bend = (sin(uTime * 5.3 + uSeed) * .10 + sin(uTime * 8.7 + uSeed * 2.) * .06) * y * y;',
    '  float x = vQ.x - bend, w = .46 * pow(max(y, 0.), .45) * pow(max(1. - y, 0.), .85) * 1.55;',
    '  float d = abs(x) / max(w, .001), body = 1. - smoothstep(.55, 1., d);',
    '  body *= smoothstep(0., .06, y);',
    '  float core = (1. - smoothstep(0., .75, d)) * smoothstep(.02, .3, y) * (1. - smoothstep(.45, .95, y));',
    '  vec3 c = mix(vec3(1., .38, .06), vec3(1., .80, .38), 1. - y) * body + vec3(1., .92, .70) * core;',
    '  c = mix(c, vec3(.30, .35, .9) * body, (1. - smoothstep(0., .16, y)) * .6);',
    '  o = vec4(c, 1.);',
    '}'].join('\n');

  var VS_FULL = HEAD + 'layout(location=0) in vec2 aQ; out vec2 vQ; void main() { vQ = aQ * 2.; gl_Position = vec4(vQ, 0., 1.); }';
  var FS_BACK = HEAD + [
    'in vec2 vQ; out vec4 o; uniform vec3 uTint, uDeep; uniform vec2 uAspect, uMid; uniform float uGlow, uFire;',
    'float noise(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }',
    'void main() {',
    '  vec2 q = (vQ - uMid) * uAspect; float d = length(q * vec2(1., .82));',
    '  vec3 c = mix(uTint, vec3(.36, .12, .52), .42) * (exp(-d * d * 2.6) * .40 + exp(-d * d * .8) * .15) + uDeep * exp(-d * d * .45) * .20;',
    '  c *= uGlow; c += vec3(.030, .012, .010) * uFire * exp(-dot(vQ, vQ) * .8);',
    '  c += (noise(gl_FragCoord.xy) - .5) / 160.;', // or the dark would show steps
    '  o = vec4(max(c, 0.), 1.);',
    '}'].join('\n');

  // The curtain: all but a heart is dark, and the heart closes.
  var FS_CLOSE = HEAD + [
    'in vec2 vQ; out vec4 o; uniform sampler2D uWords; uniform vec2 uAspect; uniform float uHeart, uFlash; uniform vec3 uTint;',
    'void main() {',
    '  vec2 p = vQ * uAspect; p.y = -p.y;',
    '  vec4 a = texture(uWords, p * .42);',
    '  float w = max(a.r, a.b * .55), g = 9.;',
    '  if (uHeart > .001) { vec2 h = p / uHeart; float u = abs(h.x); g = length(vec2(u, 1.25 * (.23 - h.y / .95) - pow(u * u + .0016, .25))); }',
    '  float far = (g - 1.) * uHeart;', // from the outline, about
    '  float dark = smoothstep(-.05, .03, far + (w - .5) * .07);',
    '  float band = exp(-pow(far / .13, 2.)) * w * (.5 + .8 * a.g) + .20 * exp(-pow(far / .24, 2.));',
    '  band *= smoothstep(.0, .12, uHeart) ;',
    '  vec3 c = vec3(1., .16, .24) * band * 1.25;',
    '  vec3 lit = vec3(1., .80, .78) * uFlash;',
    '  o = vec4(c * dark + lit * (1. - dark), max(dark, uFlash * .85));',
    '}'].join('\n');

  // ---- Small mathematics ----

  function clamp(v, a, b) { return v < a ? a : v > b ? b : v; }
  function mix(a, b, k) { return a + (b - a) * k; }
  function smooth(t, a, b) { t = clamp((t - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); }
  function part(t, a, b) { return clamp((t - a) / (b - a), 0, 1); }
  function out(k) { return 1 - Math.pow(1 - k, 3); }
  function spring(k) { return k <= 0 ? 0 : k >= 1 ? 1 : 1 - Math.exp(-6 * k) * Math.cos(7 * k); }

  function times(a, b) {
    var m = new Float32Array(16);
    for (var c = 0; c < 4; c++) for (var r = 0; r < 4; r++) {
      m[c * 4 + r] = a[r] * b[c * 4] + a[4 + r] * b[c * 4 + 1] + a[8 + r] * b[c * 4 + 2] + a[12 + r] * b[c * 4 + 3];
    }
    return m;
  }
  function move(x, y, z, s) { s = s == null ? 1 : s; return new Float32Array([s, 0, 0, 0, 0, s, 0, 0, 0, 0, s, 0, x, y, z, 1]); }
  function turnX(a) { var c = Math.cos(a), s = Math.sin(a); return new Float32Array([1, 0, 0, 0, 0, c, s, 0, 0, -s, c, 0, 0, 0, 0, 1]); }
  function turnY(a) { var c = Math.cos(a), s = Math.sin(a); return new Float32Array([c, 0, -s, 0, 0, 1, 0, 0, s, 0, c, 0, 0, 0, 0, 1]); }
  function turnZ(a) { var c = Math.cos(a), s = Math.sin(a); return new Float32Array([c, s, 0, 0, -s, c, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]); }
  function chain() { var m = arguments[0]; for (var i = 1; i < arguments.length; i++) m = times(m, arguments[i]); return m; }
  function put(m, x, y, z) {
    return [m[0] * x + m[4] * y + m[8] * z + m[12], m[1] * x + m[5] * y + m[9] * z + m[13], m[2] * x + m[6] * y + m[10] * z + m[14]];
  }

  function Random(seed) {
    return function () { seed = (seed * 16807) % 2147483647; return (seed - 1) / 2147483646; };
  }

  // ---- Surfaces ----

  var STRIDE = 16;

  /** Collects surfaces, each a grid of points. */
  function Mesh(points) {
    this.v = new Float32Array(points * STRIDE);
    this.i = new Uint16Array(points * 6);
    this.reset();
  }
  Mesh.prototype.reset = function () { this.n = this.m = 0; return this; };

  /**
   * Adds the surface whose point for a and b, both 0..1, `at` puts in p.
   * o: color, metal, kind (see FS_WORDS), size [a, b] for the words, own [a, b]
   * for the pattern, born(a, b) or [from, to] along a, flip to face the other way.
   */
  Mesh.prototype.surface = function (na, nb, at, o) {
    var from = this.n, v = this.v, p = [0, 0, 0], w = na + 1, i, j, k;
    var size = o.size, own = o.own || [1, 1], born = o.born || [0, 0], sign = o.flip ? -1 : 1, shift = o.shift || 0;
    for (j = 0; j <= nb; j++) for (i = 0; i <= na; i++) {
      var a = i / na, b = j / nb;
      at(a, b, p);
      k = (from + j * w + i) * STRIDE;
      v[k] = p[0]; v[k + 1] = p[1]; v[k + 2] = p[2];
      v[k + 6] = o.color[0]; v[k + 7] = o.color[1]; v[k + 8] = o.color[2]; v[k + 9] = o.metal || 0;
      // Words run along b if that is said to be their way, else along a.
      var wa = a * size[0] / TILE + shift, wb = b * size[1] / TILE + shift * 1.7;
      v[k + 10] = o.along ? wb : wa; v[k + 11] = o.along ? -wa : wb;
      v[k + 12] = own[2] ? own[2](a, b) : a * own[0]; v[k + 13] = b * own[1]; v[k + 14] = o.kind || 0;
      v[k + 15] = typeof born === 'function' ? born(a, b) : mix(born[0], born[1], a);
    }
    for (j = 0; j <= nb; j++) for (i = 0; i <= na; i++) {
      var l = (from + j * w + Math.max(i - 1, 0)) * STRIDE, r = (from + j * w + Math.min(i + 1, na)) * STRIDE;
      var t = (from + Math.max(j - 1, 0) * w + i) * STRIDE, u = (from + Math.min(j + 1, nb) * w + i) * STRIDE;
      var ax = v[r] - v[l], ay = v[r + 1] - v[l + 1], az = v[r + 2] - v[l + 2];
      var bx = v[u] - v[t], by = v[u + 1] - v[t + 1], bz = v[u + 2] - v[t + 2];
      var x = ay * bz - az * by, y = az * bx - ax * bz, z = ax * by - ay * bx, len = sign / (Math.sqrt(x * x + y * y + z * z) || 1);
      k = (from + j * w + i) * STRIDE;
      v[k + 3] = x * len; v[k + 4] = y * len; v[k + 5] = z * len;
    }
    for (j = 0; j < nb; j++) for (i = 0; i < na; i++) {
      var q = from + j * w + i;
      this.i[this.m++] = q; this.i[this.m++] = q + 1; this.i[this.m++] = q + w;
      this.i[this.m++] = q + 1; this.i[this.m++] = q + w + 1; this.i[this.m++] = q + w;
    }
    this.n += (na + 1) * (nb + 1);
  };

  /** Turns an outline of [radius, height] points into a round body. */
  Mesh.prototype.lathe = function (line, around, o) {
    var length = 0, widest = 0, i;
    var knots = [0];
    for (i = 1; i < line.length; i++) {
      length += Math.hypot(line[i][0] - line[i - 1][0], line[i][1] - line[i - 1][1]);
      knots.push(length);
    }
    for (i = 0; i < line.length; i++) widest = Math.max(widest, line[i][0]);
    var fine = o.fine || 1, n = (line.length - 1) * fine;
    o.size = [length, -2 * Math.PI * widest]; // seen from outside, b runs to the left
    o.along = true;
    this.surface(n, around, function (a, b, p) {
      var at = a * (line.length - 1), k = Math.min(Math.floor(at), line.length - 2), f = at - k, th = b * 2 * Math.PI;
      if (o.soft) f = f * f * (3 - 2 * f);
      var r = mix(line[k][0], line[k + 1][0], f);
      p[0] = Math.cos(th) * r; p[1] = mix(line[k][1], line[k + 1][1], f); p[2] = Math.sin(th) * r;
    }, o);
  };

  // ---- The book ----

  /** Height of the pages at u from the spine: flat when shut, arched when open. */
  function pages(u, k) {
    var arch = 0.30 + 0.86 * (1 - Math.exp(-8 * u)) - 0.22 * u * u;
    return PAGES * mix(1, arch, k);
  }

  /** The book, open by k; `turned` says how far each loose page has gone. */
  function buildBook(mesh, k, turned) {
    mesh.reset();
    var fold = Math.PI * (1 - k), co = Math.cos(fold), si = Math.sin(fold);
    // A point of the left half, which lies upon the right one until it opens.
    function left(x, y, p) { x = -x; y -= PAGES; p[0] = x * co + y * si; p[1] = PAGES - x * si + y * co; }
    function right(x, y, p) { p[0] = x; p[1] = y; }
    [right, left].forEach(function (half, h) {
      var l = h === 1, d = PAGE_D / 2, shift = 0.31 * h;
      function face(na, nb, at, o, flip) { o.flip = flip !== l; o.shift = shift; mesh.surface(na, nb, at, o); }
      // What is written on.
      face(14, 4, function (a, b, p) { half(a * PAGE_W, pages(a, k), p); p[2] = mix(-d, d, b); },
        { color: PAPER, kind: 4, size: [PAGE_W, PAGE_D], own: [1, 30], born: function (a, b) { return a * 0.5 + b * 0.3; } }, true);
      // The cut edges of the pages.
      [d, -d].forEach(function (z, s) {
        face(14, 1, function (a, b, p) { half(a * PAGE_W, pages(a, k) * b, p); p[2] = z; },
          { color: [0.60, 0.40, 0.18], kind: 4, size: [PAGE_W, PAGES], own: [1, 5], born: [0, 0.6] }, s === 1);
      });
      face(1, 4, function (a, b, p) { half(PAGE_W, pages(1, k) * a, p); p[2] = mix(-d, d, b); },
        { color: [0.60, 0.40, 0.18], size: [PAGES, PAGE_D], along: true, born: [0.3, 0.3] }, false);
      // The cover.
      var w = PAGE_W * 1.045, e = d + 0.06;
      face(6, 8, function (a, b, p) { half(a * w, -BOARD, p); p[2] = mix(-e, e, b); },
        { color: WINE, kind: 3, size: [w, 2 * e], own: [1, 1], born: function (a, b) { return a * 0.4 + b * 0.4; } }, false);
      face(6, 1, function (a, b, p) { half(a * w, 0, p); p[2] = mix(-e, e, b); }, { color: WINE, size: [w, 2 * e], born: [0, 0.5] }, true);
      [e, -e].forEach(function (z, s) {
        face(6, 1, function (a, b, p) { half(a * w, mix(-BOARD, 0, b), p); p[2] = z; }, { color: [0.62, 0.05, 0.13], size: [w, BOARD], born: [0, 0.5] }, s === 1);
      });
      face(1, 4, function (a, b, p) { half(w, mix(-BOARD, 0, a), p); p[2] = mix(-e, e, b); },
        { color: [0.62, 0.05, 0.13], size: [BOARD, 2 * e], along: true, born: [0.5, 0.5] }, false);
    });
    // The spine, from one cover round to the other.
    var end = [0, 0, 0], depth = PAGE_D / 2 + 0.06;
    left(0, -BOARD, end);
    mesh.surface(8, 6, function (a, b, p) {
      p[0] = end[0] * a - 0.10 * Math.sin(Math.PI * a) * (1 - k); p[1] = mix(-BOARD, end[1], a) - 0.02 * Math.sin(Math.PI * a) * k; p[2] = mix(-depth, depth, b);
    }, { color: WINE, size: [2 * PAGES, 2 * depth], along: true, born: [0.1, 0.1] });
    turned.forEach(function (q, i) {
      if (q <= 0 || q >= 1) return;
      var s = Math.sin(Math.PI * q);
      mesh.surface(14, 2, function (a, b, p) {
        var th = Math.PI * q + 0.9 * s * (0.35 - a);
        p[0] = a * PAGE_W * Math.cos(th);
        p[1] = PAGES + a * PAGE_W * Math.sin(th) + (pages(a, k) - PAGES) * Math.abs(Math.cos(Math.PI * q)) + 0.004;
        p[2] = mix(-PAGE_D / 2, PAGE_D / 2, b);
      }, { color: PAPER, kind: 4, size: [PAGE_W, PAGE_D], own: [1, 30], shift: 0.17 * i, flip: true });
    });
  }

  // ---- What stands on it ----

  function buildPlate(mesh) {
    mesh.reset();
    mesh.lathe([[1.06, 0], [1.13, 0.02], [1.13, 0.06], [1.06, 0.095]], 72, { color: GOLD, metal: 1, fine: 2, soft: true, born: [0, 0.2] });
    mesh.lathe([[1.045, 0.09], [1.045, 0.245]], 72, { color: GOLD, metal: 0.75, kind: 1, own: [1, 1, null], born: [0.2, 0.5] });
    // The ring needs its place around the plate, not up it.
    for (var i = mesh.n - 73 * 2, j = 0; i < mesh.n; i++, j++) {
      mesh.v[i * STRIDE + 12] = Math.floor(j / 2) / 72 * 36; mesh.v[i * STRIDE + 13] = j % 2;
    }
    mesh.lathe([[1.05, 0.24], [1.12, 0.265], [1.13, 0.30], [1.08, 0.335], [1.0, 0.345], [0.97, 0.33]], 72, { color: GOLD, metal: 1, fine: 2, soft: true, born: [0.4, 0.6] });
    mesh.lathe([[0.975, 0.33], [0.6, 0.33], [0.3, 0.33], [0.01, 0.33]], 72, { color: [0.17, 0.012, 0.06], fine: 2, born: [0.5, 1] });
    mesh.lathe([[0.90, 0.332], [0.875, 0.334]], 72, { color: GOLD, metal: 1, born: [0.6, 0.6] });
    // What holds the stem.
    mesh.lathe([[0.19, 0.33], [0.185, 0.35], [0.11, 0.375], [0.065, 0.42], [0.075, 0.45], [0.05, 0.47], [0.03, 0.47]], 28,
      { color: GOLD, metal: 1, fine: 2, soft: true, born: [0.8, 1] });
  }

  function buildStick(mesh, candle) {
    mesh.reset();
    mesh.lathe([[0.02, 0.0], [0.25, 0.0], [0.26, 0.02], [0.20, 0.05], [0.08, 0.10], [0.045, 0.15], [0.075, 0.18], [0.045, 0.215], [0.04, 0.27], [0.10, 0.35],
      [0.125, 0.43], [0.10, 0.51], [0.045, 0.565], [0.05, 0.59], [0.115, 0.615], [0.125, 0.635], [0.085, 0.655]], 28,
      { color: GOLD, metal: 1, fine: 2, soft: true, born: [0, 0.5] });
    mesh.lathe([[0.082, 0.64], [0.080, 0.64 + candle * 0.5], [0.078, 0.63 + candle], [0.068, 0.645 + candle], [0.045, 0.62 + candle], [0.008, 0.615 + candle]], 24,
      { color: WAX, fine: 2, born: [0.45, 1] });
    mesh.lathe([[0.007, 0.61 + candle], [0.006, 0.68 + candle]], 6, { color: [0.10, 0.06, 0.05], born: [1, 1] });
  }

  // ---- Stem and leaves ----

  function stemAt(t, p) {
    p[0] = 0.115 * Math.sin(2.9 * t) - 0.10 * t;
    p[1] = PLATE_Y + 0.10 + (STEM_H - 0.10) * t;
    p[2] = 0.05 * Math.sin(3.3 * t);
    return p;
  }

  // Where on the stem, around it (0 is right, half a turn left, a quarter towards
  // the viewer), how steep, how long, how wide for that.
  var LEAVES = [
    [0.30, 2.95, 0.30, 0.66, 0.34], [0.42, 0.30, 0.62, 0.74, 0.36], [0.52, 2.00, 0.95, 0.50, 0.34],
    [0.68, 3.05, 0.22, 0.46, 0.34], [0.72, 0.45, 0.85, 0.46, 0.34]
  ];

  /** The flower without its petals, grown by g, with sepals bent down by s. */
  function buildStem(mesh, g, s) {
    mesh.reset();
    var c = [0, 0, 0], grown = Math.max(g, 0.001);
    mesh.surface(44, 9, function (a, b, p) {
      var t = a * grown, th = b * 2 * Math.PI, r = mix(0.036, 0.027, t) * Math.min(1, (grown - t) * 14 + (g >= 1 ? 1 : 0.12));
      stemAt(t, c);
      p[0] = c[0] + Math.cos(th) * r; p[1] = c[1]; p[2] = c[2] + Math.sin(th) * r;
    }, { color: STALK, size: [STEM_H * grown, 0.22] });

    function blade(at, around, steep, length, width, droop, kind, young, color) {
      var dx = Math.cos(around) * Math.cos(steep), dy = Math.sin(steep), dz = Math.sin(around) * Math.cos(steep);
      // Its face is turned up and towards the viewer.
      var nx = -dx * 0.2, ny = 0.62, nz = 0.95, k = nx * dx + ny * dy + nz * dz;
      nx -= k * dx; ny -= k * dy; nz -= k * dz;
      k = 1 / Math.hypot(nx, ny, nz); nx *= k; ny *= k; nz *= k;
      var sx = ny * dz - nz * dy, sy = nz * dx - nx * dz, sz = nx * dy - ny * dx;
      stemAt(Math.min(at, 1), c);
      var ox = c[0], oy = c[1], oz = c[2], L = length * young;
      mesh.surface(18, 8, function (a, b, p) {
        var u = b * 2 - 1, f = clamp((a - 0.14) / 0.86, 0, 1), w = kind === 2 ? 0.013 : 0.02;
        w = Math.max(w * (1 - a * 0.7), width * Math.pow(Math.sin(Math.PI * Math.pow(f, 0.78)), 0.85)) * L;
        var shut = mix(1.25, 0.28, young), side = u * w * Math.cos(shut), lift = Math.abs(u) * w * Math.sin(shut) + 0.02 * L * Math.sin(a * 9 + u * 2);
        var y = a * L, bend = droop * L * a * a;
        p[0] = ox + dx * y + sx * side + nx * lift; p[1] = oy + dy * y + sy * side + ny * lift - bend; p[2] = oz + dz * y + sz * side + nz * lift;
      }, { color: color, kind: kind, size: [length, width * 2 * length], own: [1, 1], shift: at * 3 });
      // The pattern wants the way across first, and from -1 to 1.
      for (var i = mesh.n - 19 * 9, j = 0; i < mesh.n; i++, j++) {
        mesh.v[i * STRIDE + 12] = Math.floor(j / 19) / 4 - 1; mesh.v[i * STRIDE + 13] = (j % 19) / 18;
      }
    }
    LEAVES.forEach(function (l) {
      var young = out(part(g, l[0] + 0.02, l[0] + 0.34));
      if (young > 0.02) blade(l[0], l[1], l[2], l[3], l[4], 0.24, 2, young, GREEN);
    });
    // Thorns.
    [[0.12, 0.2], [0.2, 2.8], [0.34, 1.0], [0.47, 3.4], [0.58, 0.1], [0.64, 2.2], [0.78, 3.3], [0.84, 0.3], [0.9, 2.6]].forEach(function (h) {
      var young = part(g, h[0] + 0.02, h[0] + 0.12);
      if (young <= 0) return;
      stemAt(h[0], c);
      var x = c[0], y = c[1], z = c[2], dx = Math.cos(h[1]), dz = Math.sin(h[1]);
      mesh.surface(4, 5, function (a, b, p) {
        var th = b * 2 * Math.PI, r = 0.026 * (1 - a), far = (0.02 + 0.075 * a) * young, up = Math.sin(th) * r - 0.03 * a * a;
        p[0] = x + dx * far - dz * Math.cos(th) * r * 0.6; p[1] = y + up; p[2] = z + dz * far + dx * Math.cos(th) * r * 0.6;
      }, { color: [0.42, 0.36, 0.16], size: [0.08, 0.1] });
    });
    // Sepals, and the cup they grow from.
    var cup = part(g, 0.86, 1);
    if (cup > 0) {
      for (var i = 0; i < 5; i++) blade(1, 0.35 + i * 1.257, mix(1.25, -0.15, s), 0.36, 0.13, mix(0, 0.75, s), 6, cup, STALK);
      stemAt(1, c);
      var bx = c[0], by = c[1], bz = c[2];
      mesh.surface(8, 12, function (a, b, p) {
        var th = b * 2 * Math.PI, r = 0.075 * Math.sin(Math.PI * (0.12 + 0.6 * a)) * cup;
        p[0] = bx + Math.cos(th) * r; p[1] = by - 0.06 + 0.13 * a; p[2] = bz + Math.sin(th) * r;
      }, { color: STALK, size: [0.13, 0.4] });
    }
  }

  // ---- The camera ----

  // time, what it looks at (x, y, z), from which side, how high, and how wide and
  // how high a view it needs there.
  var HEAD_AT = (function () { var p = stemAt(1, [0, 0, 0]); return [p[0], p[1] + 0.17, p[2] + 0.10]; })();
  var CAMERA = [
    [0.0, 0, 1.05, 0, 0.0, 0.06, 3.3, 3.9],
    [1.5, 0, 1.05, 0, 0.0, 0.10, 3.0, 3.6],
    [2.7, 0, 0.35, 0, -0.16, 0.62, 3.9, 3.6],
    [4.5, 0, 0.45, 0, -0.10, 0.44, 3.9, 3.4],
    [7.0, 0, 1.15, 0, 0.12, 0.26, 3.8, 4.0],
    [10.5, 0, 1.62, 0, -0.10, 0.17, 3.75, 4.3],
    [12.6, 0, 1.68, 0, 0.06, 0.15, 3.75, 4.3],
    [15.0, 0, 1.95, 0, 0.10, 0.17, 2.35, 2.8],
    [16.8, 0, 1.45, 0.1, 0.02, 0.27, 2.35, 2.9],
    [17.9, HEAD_AT[0] * 0.6, HEAD_AT[1] - 0.12, HEAD_AT[2], -0.03, 0.24, 2.15, 2.5],
    [HIT, HEAD_AT[0], HEAD_AT[1] + 0.05, HEAD_AT[2] + 0.1, 0.0, 0.34, 0.42, 0.42],
    [HIT + 0.45, HEAD_AT[0], HEAD_AT[1] + 0.03, HEAD_AT[2], 0.02, 0.24, 1.5, 1.5],
    [HIT + 3.4, HEAD_AT[0], HEAD_AT[1], HEAD_AT[2], 0.10, 0.16, 2.2, 2.2]
  ];

  function cameraAt(t) {
    var i = 0;
    while (i < CAMERA.length - 2 && t > CAMERA[i + 1][0]) i++;
    var a = CAMERA[i], b = CAMERA[i + 1], k = part(t, a[0], b[0]);
    // It gathers speed towards the flower and stops dead against it.
    k = b[0] === HIT ? k * k * k * (0.35 + 0.65 * k) : a[0] === HIT ? out(k) : k * k * (3 - 2 * k);
    var o = [];
    for (var j = 1; j < 6; j++) o.push(mix(a[j], b[j], k));
    o.push(Math.exp(mix(Math.log(a[6]), Math.log(b[6]), k)), Math.exp(mix(Math.log(a[7]), Math.log(b[7]), k)));
    if (t > HIT) o[3] += 0.07 * Math.sin((t - HIT) * 0.3);
    return o;
  }

  // ---- The words themselves ----

  /** Every word once, white with a dark margin, side by side. */
  function* writeAtlas(words, font) {
    var c = document.createElement('canvas'), w = 2048, h = 1024, line = 88, px = 0, py = 0, rects = [];
    c.width = w; c.height = h;
    var x = c.getContext('2d');
    x.font = font(62); x.textBaseline = 'middle'; x.lineJoin = 'round';
    for (var n = 0; n < words.length; n++) {
      var word = words[n], wide = Math.min(Math.ceil(x.measureText(word).width) + 28, w);
      if (px + wide > w) { px = 0; py += line; }
      if (py + line > h) break;
      // A margin, so that one can be told from the next.
      x.strokeStyle = '#000'; x.lineWidth = 11; x.strokeText(word, px + 14, py + line / 2);
      x.strokeStyle = x.fillStyle = '#fff'; x.lineWidth = 2.2; x.strokeText(word, px + 14, py + line / 2);
      x.fillText(word, px + 14, py + line / 2);
      rects.push([px / w, py / h, wide / w, line / h]);
      px += wide;
      if (n % 6 === 5) yield;
    }
    // The name, which comes last, is to be met more often than any one phrase.
    for (n = 0; n < 3; n++) rects.push(rects[rects.length - 1]);
    return { canvas: c, rects: rects };
  }

  // ---- The scene ----

  function Scene(options) {
    this.options = options;
    var canvas = this.canvas = document.createElement('canvas');
    canvas.style.cssText = 'display:block;width:100%;height:100%;pointer-events:none';
    var gl = this.gl = canvas.getContext('webgl2', { alpha: false, antialias: true, depth: true, powerPreference: 'high-performance' });
    if (!gl) throw new Error('no WebGL 2');
    this.lost = false;
    this.fine = 1; // how finely to draw, less on slow phones
    canvas.addEventListener('webglcontextlost', function (e) { e.preventDefault(); this.lost = true; }.bind(this));
    this.ready = false;
  }

  Scene.prototype.program = function (vs, fs) {
    var gl = this.gl, p = gl.createProgram();
    [[gl.VERTEX_SHADER, vs], [gl.FRAGMENT_SHADER, fs]].forEach(function (s) {
      var sh = gl.createShader(s[0]);
      gl.shaderSource(sh, s[1]);
      gl.compileShader(sh);
      gl.attachShader(p, sh);
    });
    gl.linkProgram(p);
    return { p: p, at: {} };
  };

  /** Looks up where the inputs of a program are; waits for the compiler. */
  Scene.prototype.check = function (q) {
    var gl = this.gl, p = q.p;
    if (!gl.getProgramParameter(p, gl.LINK_STATUS)) {
      throw new Error(gl.getProgramInfoLog(p) + gl.getAttachedShaders(p).map(function (s) { return gl.getShaderInfoLog(s); }).join('\n'));
    }
    for (var i = gl.getProgramParameter(p, gl.ACTIVE_UNIFORMS) - 1; i >= 0; i--) {
      var name = gl.getActiveUniform(p, i).name.replace('[0]', '');
      q.at[name] = gl.getUniformLocation(p, name);
    }
  };

  Scene.prototype.buffer = function (data, target) {
    var gl = this.gl, b = gl.createBuffer();
    gl.bindBuffer(target || gl.ARRAY_BUFFER, b);
    gl.bufferData(target || gl.ARRAY_BUFFER, data, gl.STATIC_DRAW);
    return b;
  };

  /** Takes a Mesh to the graphics card, again if it has been there. */
  Scene.prototype.load = function (mesh, old) {
    var gl = this.gl, m = old || { vao: gl.createVertexArray(), v: gl.createBuffer(), i: gl.createBuffer() };
    gl.bindVertexArray(m.vao);
    gl.bindBuffer(gl.ARRAY_BUFFER, m.v);
    gl.bufferData(gl.ARRAY_BUFFER, mesh.v.subarray(0, mesh.n * STRIDE), gl.DYNAMIC_DRAW);
    gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, m.i);
    gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, mesh.i.subarray(0, mesh.m), gl.DYNAMIC_DRAW);
    if (!old) [[3, 0], [3, 3], [4, 6], [2, 10], [3, 12], [1, 15]].forEach(function (a, i) {
      gl.enableVertexAttribArray(i);
      gl.vertexAttribPointer(i, a[0], gl.FLOAT, false, STRIDE * 4, a[1] * 4);
    });
    m.count = mesh.m;
    gl.bindVertexArray(null);
    return m;
  };

  /** A grid drawn once for every group of `sizes` numbers in `data`. */
  Scene.prototype.copies = function (points, index, sizes, data, usage) {
    var gl = this.gl, vao = gl.createVertexArray(), stride = sizes.reduce(function (a, b) { return a + b; }, 0) * 4, at = 0;
    gl.bindVertexArray(vao);
    this.buffer(points);
    gl.enableVertexAttribArray(0);
    gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);
    var b = null;
    if (data) {
      b = gl.createBuffer();
      gl.bindBuffer(gl.ARRAY_BUFFER, b);
      gl.bufferData(gl.ARRAY_BUFFER, data, usage || gl.STATIC_DRAW);
      sizes.forEach(function (n, i) {
        gl.enableVertexAttribArray(i + 1);
        gl.vertexAttribPointer(i + 1, n, gl.FLOAT, false, stride, at);
        gl.vertexAttribDivisor(i + 1, 1);
        at += n * 4;
      });
    }
    this.buffer(index, gl.ELEMENT_ARRAY_BUFFER);
    gl.bindVertexArray(null);
    return { vao: vao, count: index.length, copies: data ? data.length * 4 / stride : 1, data: b };
  };

  function grid(na, nb, a0, a1, b0, b1) {
    var p = [], q = [], i, j;
    for (j = 0; j <= nb; j++) for (i = 0; i <= na; i++) p.push(mix(a0, a1, i / na), mix(b0, b1, j / nb));
    for (j = 0; j < nb; j++) for (i = 0; i < na; i++) {
      var k = j * (na + 1) + i;
      q.push(k, k + 1, k + na + 1, k + 1, k + na + 2, k + na + 1);
    }
    return [new Float32Array(p), new Uint16Array(q)];
  }

  Scene.prototype.texture = function (source) {
    var gl = this.gl, t = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D, t);
    gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, true);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, source);
    gl.generateMipmap(gl.TEXTURE_2D);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
    return t;
  };

  /** The picture that covers every surface. */
  Scene.prototype.write = function (ink, rnd) {
    var gl = this.gl, size = Math.min(2048, gl.getParameter(gl.MAX_TEXTURE_SIZE)), t = gl.createTexture(), rects = this.rects, g = grid(1, 1, -0.5, 0.5, -0.5, 0.5);
    gl.bindTexture(gl.TEXTURE_2D, t);
    gl.texStorage2D(gl.TEXTURE_2D, Math.floor(Math.log2(size)) + 1, gl.RGBA8, size, size);
    var target = gl.createFramebuffer();
    gl.bindFramebuffer(gl.FRAMEBUFFER, target);
    gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, t, 0);
    gl.viewport(0, 0, size, size);
    gl.clearColor(0, 0, 0, 1); gl.clear(gl.COLOR_BUFFER_BIT);
    gl.disable(gl.DEPTH_TEST); gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
    gl.useProgram(ink.p);
    gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, this.atlas); gl.uniform1i(ink.at.uAtlas, 0);
    [640, 540].forEach(function (count, layer) {
      var data = [];
      for (var n = 0; n < count; n++) {
        // The large ones first, or they would cover all the others.
        var r = rects[Math.floor(rnd() * rects.length)], high = mix(0.063, 0.029, Math.sqrt(n / count)) * (0.9 + 0.2 * rnd());
        var wide = high * r[2] * 2 / r[3], x = rnd(), y = rnd(), tilt = (rnd() - 0.5) * 0.24, tone = rnd();
        // What sticks out on one side comes in on the other.
        for (var ox = -1; ox <= 1; ox++) for (var oy = -1; oy <= 1; oy++) {
          if (Math.abs(x + ox - 0.5) - wide / 2 - 0.02 > 0.5 || Math.abs(y + oy - 0.5) - wide * 0.12 - high > 0.5) continue;
          data.push(x + ox, y + oy, wide, high, r[0], r[1], r[2], r[3], tilt, tone);
        }
      }
      var m = this.copies(g[0], g[1], [4, 4, 2], new Float32Array(data));
      gl.colorMask(layer === 0, layer === 0, layer === 1, false);
      this.show(m);
    }, this);
    gl.colorMask(true, true, true, true);
    gl.bindVertexArray(null);
    gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    gl.deleteFramebuffer(target);
    gl.bindTexture(gl.TEXTURE_2D, t);
    gl.generateMipmap(gl.TEXTURE_2D);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR);
    var ext = gl.getExtension('EXT_texture_filter_anisotropic');
    if (ext) gl.texParameterf(gl.TEXTURE_2D, ext.TEXTURE_MAX_ANISOTROPY_EXT, Math.min(2, gl.getParameter(ext.MAX_TEXTURE_MAX_ANISOTROPY_EXT)));
    return t;
  };

  var MOTES = 420;

  /** All that takes time, in steps short enough not to disturb what is on the screen. */
  Scene.prototype.steps = function* () {
    var gl = this.gl, o = this.options, rnd = Random(4242);
    this.words = this.program(VS_MESH, FS_WORDS);
    this.petals = this.program(VS_PETAL, FS_WORDS);
    this.bell = this.program(VS_BELL, FS_BELL);
    this.air = this.program(VS_AIR, FS_AIR);
    this.flame = this.program(VS_FLAME, FS_FLAME);
    this.back = this.program(VS_FULL, FS_BACK);
    this.curtain = this.program(VS_FULL, FS_CLOSE);
    var ink = this.program(VS_INK, FS_INK), all_ = [ink, this.words, this.petals, this.bell, this.air, this.flame, this.back, this.curtain];
    yield;
    var font = function (s) { return 'italic 700 ' + s + 'px LoveSerif, serif'; };
    var atlas = yield* writeAtlas(o.words, font);
    this.rects = atlas.rects;
    this.atlas = this.texture(atlas.canvas);
    atlas.canvas.width = 0;
    yield;

    this.mesh = new Mesh(5000);
    buildPlate(this.mesh);
    this.plate = this.load(this.mesh);
    this.sticks = STICKS_AT.map(function (s) { buildStick(this.mesh, s[2]); return this.load(this.mesh); }, this);
    buildBook(this.mesh, 0, []);
    this.book = this.load(this.mesh);
    buildStem(this.mesh, 0.01, 0);
    this.stem = this.load(this.mesh);
    this.bookState = this.stemState = -1;
    yield;

    // The rose: 40 petals, each turned on from the last by the golden angle.
    var g = grid(12, 14, -1, 1, 0, 1), all = [], n = 40, i;
    for (i = 0; i < n; i++) {
      var l = i / (n - 1);
      all.push([i * 2.39996 + 0.35 * (rnd() - 0.5), l, mix(0.13, 0.40, Math.pow(l, 0.75)), mix(0.30, 0.60, Math.pow(l, 0.85)), rnd(), rnd(), rnd(), 0]);
    }
    // The outermost one that faces the viewer is to fall.
    var best = 0, front = -2;
    for (i = n - 9; i < n; i++) if (Math.cos(all[i][0] - 0.35) > front) { front = Math.cos(all[i][0] - 0.35); best = i; }
    var loose = all.splice(best, 1)[0];
    loose[0] = 0.35;
    // More of them for when it bursts.
    var more = [];
    for (i = 0; i < 70; i++) more.push([rnd() * 6.28, 0.45 + 0.55 * rnd(), 0.24 + 0.2 * rnd(), 0.38 + 0.22 * rnd(), rnd(), rnd(), rnd(), 1]);
    // Those that come nearest first, as they hide much of the others.
    var nearness = function (p) { return (0.5 + 1.5 * p[5]) * (0.55 + 0.5 * p[6]); };
    all = all.concat(more.sort(function (a, b) { return nearness(b) - nearness(a); }));
    var flat = function (a) { return new Float32Array([].concat.apply([], a)); };
    this.rose = this.copies(g[0], g[1], [4, 4], flat(all));
    this.roseOnly = n - 1;
    this.loose = this.copies(g[0], g[1], [4, 4], flat([loose]));
    this.lying = this.copies(g[0], g[1], [4, 4], flat([[0, 0.8, 0.26, 0.40, 0.4, 0.2, 0.7, 0]]));

    g = grid(30, 64, 0, 1, 0, 2 * Math.PI);
    this.glass = this.copies(g[0], g[1], [], null);
    this.mesh.reset();
    this.mesh.lathe([[0.02, 0], [0.05, 0.01], [0.045, 0.03], [0.075, 0.06], [0.09, 0.10], [0.075, 0.145], [0.03, 0.175], [0.002, 0.18]], 24,
      { color: [0.75, 0.70, 0.80], metal: 0.9, fine: 2, soft: true, born: [0, 0.3] });
    this.knob = this.load(this.mesh);
    g = grid(1, 1, -0.5, 0.5, -0.5, 0.5);
    this.quad = this.copies(g[0], g[1], [], null);
    this.motes = new Float32Array((MOTES + 120) * 13);
    this.hung = this.copies(g[0], g[1], [4, 4, 4, 1], this.motes, gl.DYNAMIC_DRAW);
    this.seeds = [];
    for (i = 0; i < MOTES; i++) this.seeds.push([rnd(), rnd(), rnd(), rnd(), rnd(), Math.floor(rnd() * this.rects.length)]);
    yield;
    // Asking about a program that is still being compiled would hold up the page.
    var busy = gl.getExtension('KHR_parallel_shader_compile');
    for (i = 0; busy && i < 400 && all_.some(function (q) { return !gl.getProgramParameter(q.p, busy.COMPLETION_STATUS_KHR); }); i++) yield;
    for (i = 0; i < all_.length; i++) { this.check(all_[i]); if (!busy) yield; }
    this.sheet = this.write(ink, rnd);
    yield;
    // Makes the graphics card load everything now, not in the middle of the scene.
    for (i = 0; i < 4; i++) { this.draw([1, 5.5, 12, HIT + 0.5][i]); yield; }
    this.ready = true;
  };

  Scene.prototype.use = function (q) {
    var gl = this.gl;
    gl.useProgram(q.p);
    var a = q.at;
    if (a.uView) gl.uniformMatrix4fv(a.uView, false, this.view);
    if (a.uEye) gl.uniform3fv(a.uEye, this.eye);
    if (a.uRight) gl.uniform3fv(a.uRight, this.right);
    if (a.uUp) gl.uniform3fv(a.uUp, this.up);
    if (a.uBack) gl.uniform3fv(a.uBack, this.options.glow);
    if (a.uCandle) gl.uniform4fv(a.uCandle, this.candles);
    if (a.uGlow) gl.uniform1f(a.uGlow, this.glow);
    if (a.uDay) gl.uniform1f(a.uDay, this.day);
    if (a.uSway) gl.uniform1f(a.uSway, 0);
    if (a.uWords) { gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, this.sheet); gl.uniform1i(a.uWords, 0); }
    if (a.uAtlas) { gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, this.atlas); gl.uniform1i(a.uAtlas, 0); }
    return a;
  };

  Scene.prototype.show = function (m, copies) {
    var gl = this.gl;
    gl.bindVertexArray(m.vao);
    if (m.copies == null) gl.drawElements(gl.TRIANGLES, m.count, gl.UNSIGNED_SHORT, 0);
    else gl.drawElementsInstanced(gl.TRIANGLES, m.count, gl.UNSIGNED_SHORT, 0, copies || m.copies);
  };

  Scene.prototype.look = function (t, aspect) {
    var c = cameraAt(t), fovY = aspect < 1 ? 0.80 : 0.56, ty = Math.tan(fovY / 2), tx = ty * aspect;
    var far = Math.max(c[5] / 2 / tx, c[6] * (aspect < 1 ? 1 : 1.14) / 2 / ty), yaw = c[3] + 0.02 * Math.sin(t * 0.7), pitch = c[4] + 0.008 * Math.sin(t * 0.9);
    var jolt = t > HIT ? Math.exp(-(t - HIT) * 5) * 0.05 : 0;
    var at = [c[0] + jolt * Math.sin(t * 71), c[1] + jolt * Math.sin(t * 57 + 1), c[2]];
    var f = [-Math.sin(yaw) * Math.cos(pitch), -Math.sin(pitch), -Math.cos(yaw) * Math.cos(pitch)];
    var eye = [at[0] - f[0] * far, at[1] - f[1] * far, at[2] - f[2] * far];
    var r = [Math.cos(yaw), 0, -Math.sin(yaw)];
    var u = [r[1] * f[2] - r[2] * f[1], r[2] * f[0] - r[0] * f[2], r[0] * f[1] - r[1] * f[0]];
    var tilt = jolt * Math.sin(t * 43), ct = Math.cos(tilt), st = Math.sin(tilt), i;
    for (i = 0; i < 3; i++) { var a = r[i], b = u[i]; r[i] = a * ct + b * st; u[i] = b * ct - a * st; }
    function dot(v) { return v[0] * eye[0] + v[1] * eye[1] + v[2] * eye[2]; }
    var view = new Float32Array([r[0], u[0], -f[0], 0, r[1], u[1], -f[1], 0, r[2], u[2], -f[2], 0, -dot(r), -dot(u), dot(f), 1]);
    var n = 0.05, z = 40;
    var lens = new Float32Array([1 / tx, 0, 0, 0, 0, 1 / ty, 0, 0, 0, 0, (z + n) / (n - z), -1, 0, 0, 2 * z * n / (n - z), 0]);
    this.view = times(lens, view); this.eye = eye; this.right = r; this.up = u;
  };

  /** Where the fallen petal is, `t` seconds into the scene. */
  Scene.prototype.falling = function (t, head) {
    var k = t - DETACH;
    if (k <= 0) return { m: head, flat: 0 };
    var span = LANDED - DETACH, q = clamp(k / span, 0, 1);
    // Its middle: held by the flower, then swinging from side to side, then on the plate.
    var from = put(head, 0.10, 0.20, 0.34), wave = q * 9.4, calm = 1 - smooth(q, 0.80, 1);
    var fall = q < 0.12 ? q * q * 1.4 : 0.02016 + (q - 0.12) * (1 - 0.02016) / 0.88, lie = smooth(q, 0.03, 0.6);
    var x = mix(from[0], LAND[0], smooth(q, 0, 1)) + Math.sin(wave) * 0.30 * smooth(q, 0, 0.2) * calm;
    var y = mix(from[1], PLATE_Y + 0.03, fall) + 0.05 * Math.pow(Math.sin(wave), 2) * calm * lie;
    var z = mix(from[2], LAND[1], smooth(q, 0, 0.6)), size = mix(1, 0.86, lie);
    var rock = Math.cos(wave) * 0.70 * calm * smooth(q, 0, 0.15);
    return {
      m: chain(move(x, y, z), turnZ(rock), turnX(mix(0.60, 0.42 * calm, lie)), turnY(mix(-0.35, 0.9, lie)), move(-0.10 * (1 - lie) * size, mix(-0.20, -0.03, lie) * size, mix(-0.34, -0.28, lie) * size, size)),
      flat: lie
    };
  };

  /** Draws the scene as it is `t` seconds after it began, and `shut` after it was told to close. */
  Scene.prototype.draw = function (t, shut) {
    var gl = this.gl, canvas = this.canvas, dpr = Math.min(window.devicePixelRatio || 1, 2) * this.fine, i, a;
    var w = Math.max(2, Math.round((canvas.clientWidth || 200) * dpr)), h = Math.max(2, Math.round((canvas.clientHeight || 400) * dpr));
    if (canvas.width !== w || canvas.height !== h) { canvas.width = w; canvas.height = h; }
    gl.viewport(0, 0, w, h);
    var aspect = w / h;
    this.look(t, aspect);

    var fire = [0, 1].map(function (i) {
      return smooth(t, FLAME + i * 0.35, FLAME + 0.5 + i * 0.35) * (1 - smooth(t, HIT, HIT + 0.8)) * (0.90 + 0.06 * Math.sin(t * 11 + i * 2) + 0.05 * Math.sin(t * 17.3 + i));
    });
    var tops = STICKS_AT.map(function (s) { return [s[0], FLOOR + 0.70 + s[2], s[1]]; });
    this.candles = new Float32Array([tops[0][0], tops[0][1] + 0.1, tops[0][2], fire[0], tops[1][0], tops[1][1] + 0.1, tops[1][2], fire[1]]);
    var bloom = smooth(t, BLOOM, BLOOM + 3.6), glow = this.glow = 0.10 * smooth(t, 0.2, 2) + 0.90 * smooth(t, BLOOM - 0.4, BLOOM + 3.4);
    // The petals fly apart, and what is left of their speed lets them float.
    var burst = Math.max(0, t - HIT), flown = 1.2 * Math.tanh(burst / 1.2);
    this.day = mix(0.85, 0.78, bloom) + 0.5 * Math.exp(-burst * 3) * (burst > 0 ? 1 : 0);

    // The dark behind everything.
    gl.disable(gl.BLEND); gl.disable(gl.DEPTH_TEST); gl.disable(gl.SAMPLE_ALPHA_TO_COVERAGE); gl.depthMask(true);
    gl.clearColor(0, 0, 0, 1); gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
    var v = this.view, m = HEAD_AT, d = v[3] * m[0] + v[7] * m[1] + v[11] * m[2] + v[15];
    var midX = (v[0] * m[0] + v[4] * m[1] + v[8] * m[2] + v[12]) / d, midY = (v[1] * m[0] + v[5] * m[1] + v[9] * m[2] + v[13]) / d;
    a = this.use(this.back);
    gl.uniform3fv(a.uTint, this.options.glow); gl.uniform3fv(a.uDeep, this.options.deep);
    gl.uniform2f(a.uMid, clamp(midX, -1, 1), clamp(midY, -1.2, 1.2));
    gl.uniform2f(a.uAspect, aspect < 1 ? 1 : aspect, aspect < 1 ? 1 / aspect : 1);
    gl.uniform1f(a.uFire, (fire[0] + fire[1]) / 2);
    this.show(this.quad);

    // Solid things.
    gl.enable(gl.DEPTH_TEST); gl.depthFunc(gl.LEQUAL); gl.enable(gl.SAMPLE_ALPHA_TO_COVERAGE);
    a = this.use(this.words);

    var gone = 1 - part(t, HIT + 0.1, HIT + 1.1);
    var open = smooth(t, OPEN, OPEN + 1.35), turned = [];
    for (i = 0; i < 5; i++) turned.push(smooth(t, OPEN + 0.45 + i * 0.16, OPEN + 1.45 + i * 0.16));
    var state = t < OPEN ? 0 : t < OPEN + 2.2 ? t : 99;
    if (state !== this.bookState) {
      buildBook(this.mesh, open, turned);
      this.load(this.mesh, this.book);
      this.bookState = state;
      gl.useProgram(this.words.p);
    }
    // It rises out of the dark facing the viewer, lies down and opens.
    var come = out(part(t, 0.25, 1.7)), lie = smooth(t, 1.45, 2.65);
    var model = chain(move(0, mix(mix(-0.9, 1.05, come), 0, lie), 0), turnX(Math.PI / 2 * (1 - lie) * 0.96), turnZ(0), turnY(0),
      turnZ(-(1 - come) * 1.5 - 0.28 * (1 - lie) * Math.sin(Math.min(t, 2.6) * 1.2)), move(-PAGE_W / 2 * (1 - open), -PAGES * (1 - lie), 0));
    gl.uniformMatrix4fv(a.uModel, false, model);
    gl.uniform1f(a.uBorn, part(t, 0.2, 1.5) * gone);
    if (gone > 0) this.show(this.book);

    var up = part(t, PLATE, PLATE + 1.3);
    if (up > 0 && gone > 0) {
      gl.uniformMatrix4fv(a.uModel, false, chain(move(0, FLOOR - 0.30 * (1 - out(up)), 0), turnY((1 - out(up)) * 2.4)));
      gl.uniform1f(a.uBorn, up * gone);
      this.show(this.plate);
    }
    this.sticks.forEach(function (stick, i) {
      var up = part(t, STICKS + i * 0.3, STICKS + 1.3 + i * 0.3);
      if (up * gone <= 0) return;
      gl.uniformMatrix4fv(a.uModel, false, chain(move(STICKS_AT[i][0], FLOOR - 0.02, STICKS_AT[i][1]), turnY((1 - out(up)) * 3)));
      gl.uniform1f(a.uBorn, up * gone);
      this.show(stick);
    }, this);

    var growing = smooth(t, STEM, STEM + 3.0) * 0.75 + 0.25 * part(t, STEM, STEM + 3.0), sepals = smooth(t, BLOOM, BLOOM + 2.2);
    var sway = 0.0035 * Math.sin(t * 1.1) + 0.012 * Math.exp(-Math.max(0, t - DETACH) * 1.6) * Math.sin((t - DETACH) * 7) * (t > DETACH ? 1 : 0);
    if (t > STEM && gone > 0) {
      state = t > BLOOM + 2.2 ? 99 : t;
      if (state !== this.stemState) {
        buildStem(this.mesh, growing, sepals);
        this.load(this.mesh, this.stem);
        this.stemState = state;
        gl.useProgram(this.words.p);
      }
      gl.uniformMatrix4fv(a.uModel, false, move(0, 0, 0));
      gl.uniform1f(a.uBorn, gone);
      gl.uniform1f(a.uSway, sway);
      this.show(this.stem);
      gl.uniform1f(a.uSway, 0);
    }
    var bell = part(t, BELL, BELL + 2.4), bellUp = bell * bell * (3 - 2 * bell);
    var fade = 1 - smooth(t, HIT - 0.55, HIT - 0.1);
    if (bell >= 1 && fade > 0) {
      gl.uniformMatrix4fv(a.uModel, false, move(0, PLATE_Y + BELL_SIDE + BELL_TOP - 0.01, 0));
      gl.uniform1f(a.uBorn, part(t, BELL + 2.4, BELL + 2.9) * fade);
      this.show(this.knob);
    }

    // The rose.
    a = this.use(this.petals);
    var grown = smooth(t, STEM + 2.2, BLOOM + 2.6), scale = mix(0.02, 1.0, grown) * (0.55 + 0.45 * bloom);
    var top = stemAt(Math.min(growing, 1), [0, 0, 0]);
    var head = chain(move(top[0], top[1] + 0.01, top[2]), turnZ(0.07), turnX(mix(0.12, 0.60, bloom)), turnY(-0.35), move(0, 0, 0, scale));
    if (t > STEM + 2.2) {
      gl.uniformMatrix4fv(a.uModel, false, head);
      gl.uniform1f(a.uOpen, bloom * (0.97 + 0.03 * Math.sin(t * 1.3))); gl.uniform1f(a.uBorn, part(t, STEM + 2.2, STEM + 3.2));
      gl.uniform1f(a.uSway, sway); gl.uniform1f(a.uBurst, flown); gl.uniform1f(a.uFloat, burst - flown); gl.uniform1f(a.uFlat, 0);
      this.show(this.rose, burst > 0 ? 0 : this.roseOnly);
      var f = this.falling(t, head);
      gl.uniformMatrix4fv(a.uModel, false, f.m);
      gl.uniform1f(a.uSway, t > DETACH ? 0 : sway); gl.uniform1f(a.uBurst, 0); gl.uniform1f(a.uFlat, f.flat);
      if (t > DETACH) gl.uniform1f(a.uOpen, 1);
      this.show(this.loose);
    }
    var early = part(t, PLATE + 1.3, PLATE + 2.2);
    if (early * gone > 0) {
      gl.uniform1f(a.uBorn, early * gone); gl.uniform1f(a.uSway, 0); gl.uniform1f(a.uBurst, 0); gl.uniform1f(a.uOpen, 1); gl.uniform1f(a.uFlat, 1);
      [[-0.55, 0.26, 2.0, 0.72], [-0.34, 0.46, 0.5, 0.66], [0.52, 0.02, -1.9, 0.68]].forEach(function (p) {
        gl.uniformMatrix4fv(a.uModel, false, chain(move(p[0], PLATE_Y + 0.015, p[1]), turnZ(0.12), turnY(p[2]), move(0, 0, -0.18, p[3])));
        this.show(this.lying);
      }, this);
    }

    // Light upon light.
    gl.disable(gl.SAMPLE_ALPHA_TO_COVERAGE); gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE); gl.depthMask(false);
    if (bell > 0 && fade > 0) {
      a = this.use(this.bell);
      gl.uniform1f(a.uBorn, bellUp); gl.uniform1f(a.uFade, fade);
      this.show(this.glass);
    }
    a = this.use(this.flame);
    for (i = 0; i < 2; i++) if (fire[i] > 0) {
      gl.uniform3fv(a.uAt, tops[i]); gl.uniform1f(a.uTime, t); gl.uniform1f(a.uSeed, i * 2.4);
      gl.uniform1f(a.uSize, 0.36 * fire[i]);
      this.show(this.quad);
    }
    this.hang(t, fire, tops, bloom, burst, bellUp);

    // The end.
    if (shut > 0 || t > HIT - 0.12 && burst < 1.2) {
      gl.disable(gl.DEPTH_TEST); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
      a = this.use(this.curtain);
      var k = part(shut || 0, 0, SHUT - 0.15), reach = Math.hypot(1, 1 / Math.min(aspect, 1 / aspect)) * 1.9;
      // Two beats on its way.
      var beat = 0.07 * (Math.exp(-Math.pow((k - 0.52) / 0.05, 2)) + Math.exp(-Math.pow((k - 0.70) / 0.05, 2)));
      var size = k <= 0 ? 50 : k >= 1 ? 0 : k < 0.45 ? mix(reach, 0.62, out(k / 0.45)) : k < 0.78 ? 0.62 + beat : 0.62 * (1 - Math.pow((k - 0.78) / 0.22, 2));
      gl.uniform2f(a.uAspect, aspect < 1 ? 1 : aspect, aspect < 1 ? 1 / aspect : 1);
      gl.uniform1f(a.uHeart, size);
      gl.uniform1f(a.uFlash, t < HIT ? 0 : 0.55 * Math.exp(-burst * 7));
      this.show(this.quad);
    }
    gl.bindVertexArray(null);
  };

  /** Words that gather into the book and wind up around the stem, dust, sparks and glows. */
  Scene.prototype.hang = function (t, fire, tops, bloom, burst, bell) {
    var gl = this.gl, out_ = this.motes, n = 0, rects = this.rects, i, s;
    function add(x, y, z, size, rect, r, g, b, alpha, turn) {
      if (alpha <= 0.004) return;
      var k = n++ * 13;
      out_[k] = x; out_[k + 1] = y; out_[k + 2] = z; out_[k + 3] = size;
      if (typeof rect === 'number') { out_[k + 4] = out_[k + 5] = 0; out_[k + 6] = rect; out_[k + 7] = 1; }
      else { out_[k + 4] = rect[0]; out_[k + 5] = rect[1]; out_[k + 6] = rect[2]; out_[k + 7] = rect[3]; }
      out_[k + 8] = r; out_[k + 9] = g; out_[k + 10] = b; out_[k + 11] = alpha; out_[k + 12] = turn || 0;
    }
    for (i = 0; i < 2; i++) {
      add(tops[i][0], tops[i][1] + 0.12, tops[i][2], 2.5, -1, 1, 0.42, 0.10, 0.52 * fire[i]);
      add(tops[i][0], tops[i][1] + 0.12, tops[i][2], 0.75, -1, 1, 0.62, 0.24, 0.75 * fire[i]);
    }
    var glow = this.options.glow, wind = smooth(t, STEM - 0.3, STEM + 0.8) * (1 - smooth(t, BLOOM + 0.6, BLOOM + 2.6));
    var gather = 1 - smooth(t, 1.5, 2.4), dust = smooth(t, 2, 5) * (1 - 0.5 * smooth(t, HIT, HIT + 1));
    for (i = 0; i < MOTES; i++) {
      s = this.seeds[i];
      if (i < 200) {
        // From all around into the book.
        if (gather > 0) {
          var k = part(t, s[0] * 0.8, 0.9 + s[0] * 0.8), e = k * k, a = s[1] * 6.28 + (1 - e) * 2.6, far = 2.6 * (1 - e) + 0.15;
          add(Math.cos(a) * far, mix(-0.4 + 2.8 * s[2], 1.05 + (s[2] - 0.5) * 1.6, e), Math.sin(a) * far * 0.5 + 0.15, 0.10 + 0.06 * s[3], rects[s[5]],
            1, 0.62 + 0.2 * s[4], 0.32, Math.min(1, k * 5) * (1 - k * k * k) * 0.95, (s[4] - 0.5) * 0.5);
        }
        // Winding upwards around the stem.
        if (wind > 0 && i < 130) {
          var y = (s[0] + t * 0.23) % 1, b = s[1] * 6.28 + t * 1.5 + y * 5, r = 0.18 + 0.42 * s[2] * (1 - y * 0.5);
          add(Math.cos(b) * r, PLATE_Y + 0.05 + y * 1.75, Math.sin(b) * r, 0.045 + 0.035 * s[3], rects[s[5]],
            1, 0.70, 0.42, wind * Math.min(1, y * 6) * (1 - y) * 0.85, (s[4] - 0.5) * 0.4);
        }
      } else if (i < 330) {
        // Dust in the air.
        var h = (s[0] + t * (0.012 + 0.02 * s[3])) % 1, twinkle = 0.5 + 0.5 * Math.sin(t * (1 + 2 * s[4]) + i);
        add((s[1] - 0.5) * 4.4 + 0.1 * Math.sin(t * 0.5 + i), h * 3.6 + 0.1, (s[2] - 0.5) * 2.6, 0.018 + 0.03 * s[3] * s[3], -1,
          mix(1, glow[0] + 0.5, s[4]), mix(0.72, glow[1] + 0.4, s[4]), mix(0.45, glow[2] + 0.5, s[4]), dust * (0.25 + 0.75 * twinkle * twinkle) * Math.min(1, h * 8, (1 - h) * 8));
      } else {
        // Sparks, on the gold and wherever the glass is just being made.
        var c = s[0] * 6.28, blink = Math.pow(Math.max(0, Math.sin(t * (0.9 + s[2]) + i * 1.7)), 14);
        if (i < 372) add(Math.cos(c) * 1.12, FLOOR + 0.28 * s[1] + 0.03, Math.sin(c) * 1.12, 0.22 + 0.16 * s[3], -2, 1, 0.80, 0.45, smooth(t, PLATE + 0.8, PLATE + 2) * blink * 0.9);
        else if (bell > 0 && bell < 1) {
          var side = bell < 0.6, q = side ? 0 : (bell - 0.6) / 0.4 * 1.5708, br = side ? BELL_R : BELL_R * Math.cos(q);
          add(Math.cos(c) * br, PLATE_Y + (side ? bell / 0.6 * BELL_SIDE : BELL_SIDE + BELL_TOP * Math.sin(q)) - 0.10 * s[1], Math.sin(c) * br, 0.10 + 0.14 * s[3], -2, 0.85, 0.90, 1,
            0.55 + 0.45 * Math.sin(t * 20 + i));
        }
      }
    }
    // A ring of light where the petal touches down.
    var since = t - LANDED + 0.05;
    if (since > 0 && since < 1.4) for (i = 0; i < 46; i++) {
      s = this.seeds[i];
      var th = i / 46 * 6.28, rad = 0.34 + 0.55 * out(since / 1.4);
      add(LAND[0] + Math.cos(th) * rad * 0.7, PLATE_Y + 0.02 + 0.22 * s[0] * Math.sin(Math.PI * since / 1.4), LAND[1] - 0.05 + Math.sin(th) * rad * 0.35, 0.05 + 0.03 * s[1], rects[s[5]],
        1, 0.50, 0.46, Math.sin(Math.PI * Math.pow(since / 1.4, 0.6)) * 0.55, 0);
    }
    if (burst > 0) add(HEAD_AT[0], HEAD_AT[1], HEAD_AT[2] - 0.3, 5, -1, 1, 0.30, 0.32, 0.9 * Math.exp(-burst * 1.1));
    // As the seal of light when the heart has shut.
    var a2 = this.use(this.air);
    gl.bindBuffer(gl.ARRAY_BUFFER, this.hung.data);
    gl.bufferSubData(gl.ARRAY_BUFFER, 0, out_.subarray(0, n * 13));
    if (n) this.show(this.hung, n);
    return a2;
  };

  // ---- For the page ----

  var scene = null, loading = null, running = 0;
  var showing = false, closed = null; // whether it is on the screen, and whom to tell when it has closed

  function prepare(options) {
    if (loading) return loading;
    loading = Promise.resolve().then(function () {
      // Flutter loads the same file, so it need not come over the network twice.
      var face = new FontFace('LoveSerif', 'url(' + options.font + ')', { style: 'italic', weight: '300 700' });
      return face.load().then(function (f) { document.fonts.add(f); }).catch(function () {});
    }).then(function () {
      var s = new Scene(options), steps = s.steps();
      return new Promise(function (done, failed) {
        (function step() {
          try {
            if (steps.next().done) { scene = s; done(s); } else setTimeout(step, 12);
          } catch (e) { failed(e); }
        })();
      });
    });
    loading.catch(function (e) { console.warn('The rose cannot be shown:', e); });
    return loading;
  }

  /** Gets the scene ready ahead of time. options: { words, glow, deep, font }, as JSON. */
  window.loveRosePrepare = function (options) {
    options = JSON.parse(options);
    var key = JSON.stringify([options.words, options.glow, options.deep]);
    if (loading && prepare.key !== key) {
      // Another greeting: only the colours can change without writing it all again.
      loading.then(function (s) { var x = s.gl.getExtension('WEBGL_lose_context'); if (x) x.loseContext(); }).catch(function () {});
      loading = scene = null;
    }
    if (scene && scene.lost) loading = scene = null;
    prepare.key = key;
    prepare(options);
  };

  /** Plays it in `host` and calls `done` once all has happened, or soon if it cannot be
   *  shown. The petals go on floating until loveRoseClose or loveRoseStop. */
  window.loveRosePlay = function (host, done) {
    var mine = ++running, time = 0, last = 0, shut = 0, told = false;
    showing = true; closed = null;
    function tell() { if (!told) { told = true; done(); } }
    function finish() {
      if (mine !== running) return;
      running++; showing = false;
      tell();
      if (closed) closed();
    }
    if (!loading) return setTimeout(finish, 300);
    var patience = setTimeout(finish, 6000);
    loading.then(function (s) {
      clearTimeout(patience);
      if (mine !== running) return;
      host.appendChild(s.canvas);
      s.canvas.style.opacity = 0;
      var steps = [], before = 0, coarser = s.fine > 0.5;
      // Where frames take too long, draw more coarsely, as long as that helps.
      function watch(step) {
        steps.push(step);
        if (!coarser || steps.length < 24) return;
        var usual = steps.sort(function (a, b) { return a - b; })[12];
        steps = [];
        if (before && usual > before * 0.9) { s.fine /= 0.78; coarser = false; return; }
        before = 0;
        if (usual > 21) { before = usual; s.fine *= 0.78; coarser = s.fine > 0.5; }
      }
      function frame(now) {
        if (mine !== running) return;
        if (s.lost) return finish();
        if (last) {
          // However slow the frames, the scene keeps its pace. Only after a pause,
          // as when the phone was locked, does it go on from where it was.
          var paused = now - last > 700;
          var step = paused ? 0.03 : (now - last) / 1000;
          time += step;
          if (closed) shut += step;
          if (!paused) watch(now - last);
        }
        last = now;
        s.canvas.style.opacity = Math.min(1, time / 0.6);
        try { s.draw(time, Math.min(shut, SHUT)); } catch (e) { console.warn(e); return finish(); }
        if (time >= STAY) tell();
        if (shut >= SHUT) return finish();
        requestAnimationFrame(frame);
      }
      requestAnimationFrame(frame);
    }).catch(function () { clearTimeout(patience); finish(); });
  };

  /** Lets the heart close the screen and then calls `done`. */
  window.loveRoseClose = function (done) {
    if (showing) closed = done; else setTimeout(done, 0);
  };

  window.loveRoseStop = function () { running++; showing = false; };

  // For trying it out by hand: loveRoseDebug.prepare({...}).then(scene => scene.draw(12)).
  window.loveRoseDebug = { prepare: prepare };
})();
