// The love story in Paris. Inside a snow globe Paris turns under the light of its
// tower; the name on the foot of the globe is a button. It takes one through the
// glass to a young man who kneels down with a ring, and to a girl who hides her
// face for joy. The ring bursts into her name, and a balloon carries both away.
//
// Everything is made of tiny particles. What is solid is drawn twice: first as
// dark discs, which hide whatever is behind them, then as light upon them. A
// person is 1.7 units high and the tower 60; y is up, and the two of them stand
// at the end of an avenue that runs from the tower towards -z.
(function () {
  'use strict';

  // ---- When things happen, in seconds after the name was pressed ----

  var GLASS = 1.5, MEET = 5.4, KNEEL = 6.0, SHY = 7.2, RING = 8.7;
  var CHORUS = 11.8; // what the song is cut for, see index.html
  var LIFT = 17.6, STAY = 30;

  /** Where one can skip to: the couple, the ring, the name, the balloon. */
  var PARTS = [0, MEET, RING, CHORUS, LIFT + 1.6];

  // ---- Sizes ----

  var TALL = 60;
  var GLOBE = [0, 26, 0], GLOBE_R = 38;
  var COUPLE = [0.66, 0, -100.45], HER = 1.42, ASIDE = 0.6; // he looks towards her, to the right of the picture and away from the viewer
  var BOX = [0.60, 1.17, 0.02];
  var MAGIC = 14000, SNOW = 1500, NUMBER = 7000;
  var PI = Math.PI;

  // ---- Shaders ----

  var HEAD = '#version 300 es\nprecision highp float;\n';

  // How large a dot is, given its size in pixels, and how much fainter it gets
  // where it is out of focus or would be too small to be seen.
  var DOT = [
    'uniform float uPx, uLeast; uniform vec2 uFocus; out float vBlur;',
    'vec2 dot_(float size, float far) {',
    '  float s = max(size, uLeast), a = min(1., size * size / (uLeast * uLeast));',
    '  float coc = uFocus.y * uPx * abs(1. / uFocus.x - 1. / max(far, 1e-4));',
    '  float w = min(sqrt(s * s + coc * coc), 44. * uLeast);',
    '  vBlur = clamp(coc / (s * 2.) - .5, 0., 1.);',
    '  return vec2(w, a * pow(s / w, 1.62));',
    '}'].join('\n');

  var VS_DUST = HEAD + DOT + [
    'layout(location=0) in vec3 aP; layout(location=1) in vec3 aN; layout(location=2) in vec3 aC; layout(location=3) in vec4 aS;',
    'uniform mat4 uBones[16]; uniform mat4 uView; uniform vec3 uEye, uKey, uKeyC, uFill, uRim;',
    'uniform float uTime, uShow, uSolid, uSize, uBright, uAir; uniform vec2 uNear;',
    'out vec4 vC;',
    'void main() {',
    '  mat4 m = uBones[int(aS.z + .5)];',
    '  vec3 p = (m * vec4(aP, 1.)).xyz, n = mat3(m) * aN;',
    '  float body = step(1e-6, dot(n, n));',
    '  if (body > .5) n = normalize(n);',
    '  vec3 e = uEye - p; float far = length(e); e /= far;',
    '  float gap = aS.x * uSize, f = dot(n, e);',
    '  if (uSolid > .5) p -= n * gap * mix(.9, 1.6, uAir);',
    // Strewn about, not in rows like beads, and some of them are always flying off.
    '  float leaves = 0.;',
    '  if (uSolid < .5 && body > .5 && uAir > 0.) {',
    '    vec3 h = fract(sin(aS.y * vec3(127.1, 311.7, 74.7) * 43.7) * 43758.5453);',
    '    leaves = step(.86, h.x) * uAir; float way = fract(h.y + uTime * (.10 + .14 * h.z));',
    '    vec3 off = h - .5; off -= n * dot(off, n);',
    '    p += uAir * gap * (off * 1.7 + n * (h.z * .5 + leaves * way * 9.) + leaves * way * vec3(sin(uTime + h.y * 40.), 2., cos(uTime * .8 + h.z * 40.)) * 1.6);',
    '    leaves *= way;',
    '    gap *= mix(1., .36 + .70 * h.y * h.y, uAir);',
    '  }',
    '  vec4 q = uView * vec4(p, 1.);',
    '  vec3 c = aC;',
    '  if (body > .5) c = aC * (uFill + uKeyC * max(dot(n, uKey), 0.)) + uRim * (.25 + aC) * pow(1. - clamp(f, 0., 1.), 3.) * (1. - .8 * uSolid);',
    '  float px = gap * uPx / max(q.w, 1e-4), near = smoothstep(uNear.x, uNear.y, q.w);',
    '  if (uSolid > .5) {',
    '    gl_PointSize = clamp(px * mix(2.5, 3.2, uAir), 1., 120.);',
    '    vC = vec4(c * mix(.22, .10, uAir), uShow * mix(1., .05, uAir)); vBlur = 0.;',
    '  } else {',
    '    vec2 d = dot_(px * .72, q.w);',
    '    float r = aS.y, blink = pow(max(0., sin(uTime * (1.2 + 2. * r) + r * 90.)), 26.);',
    '    float light = .82 + .18 * sin(uTime * (1. + 3. * r) + r * 60.) + aS.w * blink * 4.;',
    '    gl_PointSize = d.x;',
    '    vC = vec4(c * light * mix(1., 2.5, uAir) * (1. - leaves) * uBright * uShow * near * d.y * (body > .5 ? smoothstep(-.02, .2, f) : 1.), 1.);',
    '  }',
    '  gl_Position = q;',
    '  if (near * uShow < .004 || (uSolid > .5 ? body < .5 : body > .5 && f < -.02)) gl_Position = vec4(2., 2., 2., 1.);',
    '}'].join('\n');
  var FS_SOLID = HEAD + 'in vec4 vC; out vec4 o; void main() { vec2 d = gl_PointCoord * 2. - 1.; if (dot(d, d) > 1.) discard; o = vC; }';
  var FS_DUST = HEAD + [
    'in vec4 vC; in float vBlur; out vec4 o;',
    'void main() {',
    '  float d = length(gl_PointCoord * 2. - 1.);',
    '  float sharp = exp(-d * d * 3.2) * smoothstep(1., .8, d), disc = smoothstep(1., .86, d) * (.52 + .4 * smoothstep(.45, .92, d));',
    '  o = vec4(vC.rgb * mix(sharp, disc, vBlur), 1.);',
    '}'].join('\n');

  // Snow in the globe, then all around: every flake has a place of its own in a
  // box that is repeated without end.
  var VS_SNOW = HEAD + DOT + [
    'layout(location=0) in vec4 aR;',
    'uniform mat4 uView; uniform float uTime, uShow, uSize; uniform vec3 uMid, uBox, uWind, uC, uC2; uniform vec4 uBall;',
    'out vec4 vC;',
    'void main() {',
    '  vec3 p = aR.xyz * uBox + uWind * uTime * (.6 + .8 * aR.w) + .03 * uBox * sin(uTime * (.5 + aR.w) + aR.yzx * 40.);',
    '  p = uMid + mod(p - uMid, uBox) - uBox * .5;',
    '  vec3 h = abs(p - uMid) / uBox * 2.; float side = (1. - smoothstep(.75, 1., max(h.x, max(h.y, h.z))));',
    '  if (uBall.w > 0.) side = smoothstep(1., .9, length(p - uBall.xyz) / uBall.w);',
    '  vec4 q = uView * vec4(p, 1.);',
    '  vec2 d = dot_(uSize * (.5 + aR.w * aR.w) * uPx / max(q.w, 1e-4), q.w);',
    '  gl_PointSize = d.x; gl_Position = q;',
    '  vC = vec4(mix(uC, uC2, step(.6, fract(aR.w * 7.))) * uShow * side * d.y * (.5 + .5 * sin(uTime * (1. + aR.w * 2.) + aR.x * 50.)) * smoothstep(.2, 1.2, q.w), 1.);',
    '}'].join('\n');

  // What bursts out of the ring: some of it becomes the name, and all of it the balloon.
  var VS_MAGIC = HEAD + DOT + [
    'layout(location=0) in vec3 aP; layout(location=1) in vec3 aB; layout(location=2) in vec3 aC; layout(location=3) in vec4 aS;',
    'uniform mat4 uView, uPlane, uBalloon; uniform vec3 uFrom, uWord, uPale; uniform float uT, uLift, uTime, uShow, uSize;',
    'out vec4 vC; out float vHeart;',
    'float ease(float k) { k = clamp(k, 0., 1.); return k * k * (3. - 2. * k); }',
    'void main() {',
    '  float r = aS.x, s = aS.y, wild = step(aS.w, .32);',
    '  float a = s * 6.2832, b = aS.z * 2. - 1., c = sqrt(1. - b * b); vec3 way = vec3(c * cos(a), b, c * sin(a));',
    '  float out_ = 1. - exp(-uT * (1.4 + r));',
    '  vec3 flown = uFrom + way * out_ * mix(5., 11., r) + vec3(0., .5, 0.) * uT + .3 * sin(uTime * .8 + vec3(r, s, r + s) * 40.);',
    '  vec3 told = (uPlane * vec4(aP + .006 * sin(uTime * 1.7 + vec3(r, s, r) * 50.), 1.)).xyz;',
    '  float g = ease((uT - .15 - .8 * r) / 1.15) * (1. - wild);',
    '  vec3 p = mix(flown, told, g); p += cross(way, vec3(0., 1., 0.)) * sin(3.1416 * g) * 1.2;',
    '  float h = ease((uLift - 1.1 * s) / 1.7);',
    '  vec3 ball = (uBalloon * vec4(aB, 1.)).xyz, mid = (uBalloon * vec4(0., 5., 0., 1.)).xyz;',
    '  vec3 q3 = mix(p, ball, h); float turn = (1. - h) * h * 9.; vec2 d2 = q3.xz - mid.xz;',
    '  q3.xz = mid.xz + mat2(cos(turn), sin(turn), -sin(turn), cos(turn)) * d2;',
    '  vec4 q = uView * vec4(q3, 1.);',
    '  float wave = pow(max(0., sin(aP.x * 1.1 - aP.y * .5 - uTime * 2.2)), 10.);',
    '  vec3 col = mix(mix(mix(uWord, vec3(1., .72, .30), wild * step(.4, s)), uPale, .25 + .75 * s * s), vec3(1., .98, .9), wave * .8 * g); col = mix(col, aC, h);',
    '  float big = wild * step(aS.w, .035);',
    '  vHeart = big * (1. - h);',
    '  vec2 d = dot_(uSize * (.55 + .9 * r * r + 5. * vHeart) * uPx / max(q.w, 1e-4), q.w);',
    '  gl_PointSize = d.x * step(.05, uT); gl_Position = q;',
    '  float light = mix(1.5, 2.3, g) * (.8 + .2 * sin(uTime * (1. + 4. * r) + s * 50.)) + wave * g;',
    '  vC = vec4(col * light * d.y * uShow * smoothstep(.1, .8, q.w) * smoothstep(0., .12, uT) * mix(1., .45, vHeart), 1.);',
    '}'].join('\n');
  var FS_MAGIC = HEAD + [
    'in vec4 vC; in float vBlur, vHeart; out vec4 o;',
    'void main() {',
    '  vec2 p = gl_PointCoord * 2. - 1.; float d = length(p), sharp = exp(-d * d * 3.2) * smoothstep(1., .8, d);',
    '  if (vHeart > .02) {',
    '    vec2 q = vec2(p.x, -p.y - .28) * .92; float h = abs(atan(q.x, q.y) / 3.1416), e = (13. * h - 22. * h * h + 10. * h * h * h) / (6. - 5. * h);',
    '    sharp = mix(sharp, smoothstep(.05, -.07, length(q) - e), vHeart);',
    '  }',
    '  o = vec4(vC.rgb * sharp, 1.);',
    '}'].join('\n');

  // Fireworks: each dot flies its own way out of its rocket.
  var VS_FIRE = HEAD + DOT + [
    'layout(location=0) in vec3 aP; layout(location=1) in vec3 aN; layout(location=2) in vec3 aC; layout(location=3) in vec4 aS;',
    'uniform mat4 uView, uModel; uniform float uT, uTime, uShow, uSize; out vec4 vC;',
    'void main() {',
    '  float t = mod(uT - aS.x, aS.y), on = step(aS.x, uT), out_ = 1. - exp(-t * 2.1);',
    '  vec3 p = aN + aP * out_ * aS.z - vec3(0., .9 * t * t, 0.);',
    '  vec4 q = uView * uModel * vec4(p, 1.);',
    '  float fade = exp(-t * 1.25) * smoothstep(3.6, 2.2, t), glit = .55 + .45 * sin(uTime * 17. + aS.w * 80.);',
    '  vec2 d = dot_(uSize * uPx / max(q.w, 1e-4), q.w);',
    '  gl_PointSize = d.x; gl_Position = q;',
    '  vC = vec4(mix(vec3(1.), aC, smoothstep(0., .5, t)) * fade * mix(1., glit, smoothstep(.5, 1.2, t)) * on * d.y * uShow * 2.2, 1.);',
    '}'].join('\n');

  // A number that gathers in front of everything.
  var VS_NUMBER = HEAD + DOT + [
    'layout(location=0) in vec3 aP; layout(location=1) in vec4 aR;',
    'uniform mat4 uView, uPlane; uniform vec3 uWord, uPale; uniform float uT, uTime, uShow, uSize; out vec4 vC;',
    'void main() {',
    '  float k = clamp((uT - aR.x * .8) / 1.3, 0., 1.); k = 1. - (1. - k) * (1. - k) * (1. - k);',
    '  float a = aR.y * 6.2832; vec3 p = aP + (1. - k) * vec3(cos(a), sin(a), aR.z - .5) * (3. + 6. * aR.z) + .01 * sin(uTime * 1.6 + aR.xyz * 60.);',
    '  vec4 q = uView * uPlane * vec4(p, 1.);',
    '  vec2 d = dot_(uSize * (.6 + .8 * aR.w * aR.w) * uPx / max(q.w, 1e-4), q.w);',
    '  float wave = pow(max(0., sin(p.x * .9 - uTime * 1.8)), 12.);',
    '  gl_PointSize = d.x; gl_Position = q; vC = vec4((mix(uWord, uPale, .3 + .7 * aR.w) * (.85 + .15 * sin(uTime * 2. + aR.z * 60.)) + wave * .8) * min(1., k * 3.) * d.y * uShow, 1.);',
    '}'].join('\n');

  // The light that turns on top of the tower.
  var VS_BEAM = HEAD + [
    'layout(location=0) in vec2 aP; uniform mat4 uView; uniform vec3 uEye, uAt, uWay; uniform float uLong, uWide; out vec3 vP; out float vFace;',
    'void main() {',
    '  vec3 to = normalize(uEye - uAt), side = normalize(cross(uWay, to) + vec3(1e-4));',
    '  float w = .03 + .97 * aP.x; vP = vec3(aP.x, aP.y * 2. * w, w); vFace = max(0., dot(uWay, to));',
    '  gl_Position = uView * vec4(uAt + uWay * aP.x * uLong + side * aP.y * 2. * uWide * w, 1.);',
    '}'].join('\n');
  var FS_BEAM = HEAD + [
    'in vec3 vP; in float vFace; uniform vec3 uC; out vec4 o;',
    'void main() { float x = vP.x, y = vP.y / vP.z; o = vec4(uC * exp(-y * y * 4.5) * smoothstep(1., .5, abs(y)) * (.10 / (x + .10)) * pow(1. - x, 1.3) * (1. + 2.5 * pow(vFace, 6.)), 1.); }'].join('\n');

  // A soft light, always turned towards the viewer.
  var VS_GLOW = HEAD + [
    'layout(location=0) in vec2 aP; uniform mat4 uView; uniform vec3 uRight, uUp, uAt; uniform float uR; out vec2 vP;',
    'void main() { vP = aP * 2.; gl_Position = uView * vec4(uAt + (uRight * vP.x + uUp * vP.y) * uR, 1.); }'].join('\n');
  var FS_GLOW = HEAD + [
    'in vec2 vP; uniform vec3 uC; uniform float uStar; out vec4 o;',
    'void main() {',
    '  float d = length(vP), k = (.25 * exp(-d * d * 9.) + .75 * exp(-d * 7.)) * smoothstep(1., .5, d);',
    '  if (uStar > 0.) { vec2 a = abs(vP); k = .7 * exp(-d * d * 60.) + (.012 / (a.x * 9. + .012) * exp(-a.y * 5.) + .012 / (a.y * 9. + .012) * exp(-a.x * 5.)) * smoothstep(1., .2, d) * uStar; }',
    '  o = vec4(uC * k, 1.);',
    '}'].join('\n');

  // All over the screen.
  var VS_FLAT = HEAD + 'layout(location=0) in vec2 aP; out vec2 vP; void main() { vP = aP * 2.; gl_Position = vec4(vP, 1., 1.); }';
  var FS_SKY = HEAD + [
    'in vec2 vP; uniform vec3 uRight, uUp, uTo, uTop, uLow, uGround, uWarm; uniform vec2 uTan; uniform float uShift, uOpen, uMidY; out vec4 o;',
    'void main() {',
    '  vec3 d = normalize(uTo + uRight * vP.x * uTan.x + uUp * (vP.y - uShift) * uTan.y);',
    '  float h = d.y, up = clamp(h * 1.7, 0., 1.);',
    '  vec3 sky = mix(uLow, uTop, pow(up, .42)) + uWarm * exp(-max(h, 0.) * 11.) * .5;',
    '  sky = mix(sky, uGround + (uLow * .55 + uWarm * .30) * exp(h * 8.), smoothstep(.006, -.02, h));',
    '  vec2 m = vP * vec2(uTan.x / uTan.y, 1.) - vec2(0., uMidY);',
    '  vec3 still = uTop * .55 + uLow * .85 * exp(-dot(m, m) * 2.6);',
    '  o = vec4(mix(still, sky, uOpen), 1.);',
    '}'].join('\n');
  var FS_BLUR = HEAD + [
    'in vec2 vP; uniform sampler2D uPic; uniform vec2 uStep; uniform float uCut; out vec4 o;',
    'void main() {',
    '  vec2 p = vP * .5 + .5; vec3 c = texture(uPic, p).rgb * .227;',
    '  c += (texture(uPic, p + uStep * 1.385).rgb + texture(uPic, p - uStep * 1.385).rgb) * .316;',
    '  c += (texture(uPic, p + uStep * 3.231).rgb + texture(uPic, p - uStep * 3.231).rgb) * .0703;',
    '  o = vec4(min(c, vec3(uCut)), 1.);',
    '}'].join('\n');
  var FS_VEIL = HEAD + 'uniform vec3 uC; out vec4 o; void main() { o = vec4(uC, 1.); }';
  // Bright, yet without turning pale.
  var FS_SHOW = HEAD + [
    'in vec2 vP; uniform sampler2D uPic, uSoft, uWide; uniform float uFlash, uDim; uniform vec3 uTint; out vec4 o;',
    'void main() {',
    '  vec2 p = vP * .5 + .5;',
    '  vec3 c = texture(uPic, p).rgb * uDim + texture(uSoft, p).rgb * .50 * uDim + texture(uWide, p).rgb * .42 * uDim;',
    '  c += uTint * uFlash * (.35 + 1.2 * exp(-dot(vP, vP) * 1.1));',
    '  float top = max(c.r, max(c.g, c.b)) + 1e-5; vec3 hue = c / top;',
    '  float pale = clamp(top - 1.5, 0., 3.) / 3. * .6; c = mix(hue, vec3(1.), pale) * (1. - exp(-top * 1.2));',
    '  float g = dot(c, vec3(.33)); c = clamp(g + (c - g) * 1.15, 0., 1.);',
    '  c *= 1. - .22 * dot(vP, vP) * .5;',
    '  float n = fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5453);',
    '  o = vec4(pow(c, vec3(.92)) + (n - .5) / 255., 1.);',
    '}'].join('\n');

  // ---- Small mathematics ----

  function clamp(v, a, b) { return v < a ? a : v > b ? b : v; }
  function mix(a, b, k) { return a + (b - a) * k; }
  function part(t, a, b) { return clamp((t - a) / (b - a), 0, 1); }
  function smooth(t, a, b) { t = part(t, a, b); return t * t * (3 - 2 * t); }
  function mix3(a, b, k) { return [mix(a[0], b[0], k), mix(a[1], b[1], k), mix(a[2], b[2], k)]; }
  function add(a, b) { return [a[0] + b[0], a[1] + b[1], a[2] + b[2]]; }
  function sub(a, b) { return [a[0] - b[0], a[1] - b[1], a[2] - b[2]]; }
  function mul(a, k) { return [a[0] * k, a[1] * k, a[2] * k]; }
  function dot(a, b) { return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]; }
  function cross(a, b) { return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]; }
  function unit(a) { return mul(a, 1 / (Math.hypot(a[0], a[1], a[2]) || 1)); }
  function bell(v, w) { v /= w; return Math.exp(-v * v); }
  function rgb(h) { var n = parseInt(h, 16); return [(n >> 16) / 255, (n >> 8 & 255) / 255, (n & 255) / 255]; }

  function times(a, b) {
    var m = new Float32Array(16);
    for (var i = 0; i < 4; i++) for (var j = 0; j < 4; j++) {
      m[i * 4 + j] = a[j] * b[i * 4] + a[4 + j] * b[i * 4 + 1] + a[8 + j] * b[i * 4 + 2] + a[12 + j] * b[i * 4 + 3];
    }
    return m;
  }
  function move(p, s) { s = s == null ? 1 : s; return new Float32Array([s, 0, 0, 0, 0, s, 0, 0, 0, 0, s, 0, p[0], p[1], p[2], 1]); }
  function turnX(a) { var c = Math.cos(a), s = Math.sin(a); return new Float32Array([1, 0, 0, 0, 0, c, s, 0, 0, -s, c, 0, 0, 0, 0, 1]); }
  function turnY(a) { var c = Math.cos(a), s = Math.sin(a); return new Float32Array([c, 0, -s, 0, 0, 1, 0, 0, s, 0, c, 0, 0, 0, 0, 1]); }
  function turnZ(a) { var c = Math.cos(a), s = Math.sin(a); return new Float32Array([c, s, 0, 0, -s, c, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]); }
  function chain() { var m = arguments[0]; for (var i = 1; i < arguments.length; i++) m = times(m, arguments[i]); return m; }
  function put(m, p) {
    return [m[0] * p[0] + m[4] * p[1] + m[8] * p[2] + m[12], m[1] * p[0] + m[5] * p[1] + m[9] * p[2] + m[13], m[2] * p[0] + m[6] * p[1] + m[10] * p[2] + m[14]];
  }
  function way(m, p) { return [m[0] * p[0] + m[4] * p[1] + m[8] * p[2], m[1] * p[0] + m[5] * p[1] + m[9] * p[2], m[2] * p[0] + m[6] * p[1] + m[10] * p[2]]; }
  var SAME = move([0, 0, 0]);

  function Random(seed) {
    return function () { seed |= 0; seed = seed + 0x6D2B79F5 | 0; var t = Math.imul(seed ^ seed >>> 15, 1 | seed); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
  }

  // ---- Clouds of particles ----

  /** place, direction, colour; then how far apart they are, a number of its own, which bone moves it, how much it sparkles. */
  var ROOM = 13;

  function Cloud(seed) {
    this.data = new Float32Array(ROOM * 4096);
    this.n = 0;
    this.rnd = Random(seed);
    this.at = null; // a matrix for whatever is added
  }

  Cloud.prototype.dot = function (p, n, c, light, gap, bone, spark) {
    if ((this.n + 1) * ROOM > this.data.length) { var more = new Float32Array(this.data.length * 2); more.set(this.data); this.data = more; }
    if (this.at) { p = put(this.at, p); if (n) n = way(this.at, n); }
    var d = this.data, k = this.n++ * ROOM;
    d[k] = p[0]; d[k + 1] = p[1]; d[k + 2] = p[2];
    if (n) { d[k + 3] = n[0]; d[k + 4] = n[1]; d[k + 5] = n[2]; } else d[k + 3] = d[k + 4] = d[k + 5] = 0;
    d[k + 6] = c[0] * light; d[k + 7] = c[1] * light; d[k + 8] = c[2] * light;
    d[k + 9] = gap; d[k + 10] = this.rnd(); d[k + 11] = bone || 0; d[k + 12] = spark || 0;
  };

  /** Dots along a broken line. */
  Cloud.prototype.line = function (path, n, color, light, gap, spread, spark) {
    var far = [0], i, r = this.rnd;
    for (i = 1; i < path.length; i++) far.push(far[i - 1] + Math.hypot.apply(null, sub(path[i], path[i - 1])));
    var all = far[far.length - 1], j = 1;
    for (i = 0; i < n; i++) {
      var d = (i + r()) / n * all;
      while (j < path.length - 1 && far[j] < d) j++;
      var p = mix3(path[j - 1], path[j], (d - far[j - 1]) / (far[j] - far[j - 1] || 1));
      if (spread) p = [p[0] + (r() - 0.5) * spread, p[1] + (r() - 0.5) * spread, p[2] + (r() - 0.5) * spread];
      this.dot(p, null, color, light * (0.7 + 0.5 * r()), gap, 0, spark);
    }
  };

  /** Dots spread evenly over the surface that `f(u, v)` describes, closed in u. `color` may depend on the place. */
  Cloud.prototype.skin = function (f, n, color, bone, light, spark) {
    var E = 1e-3, N = 18, most = 0, sum = 0, i, j, u, v;
    function span(u, v, p) { return cross(sub(f(u + E, v), p), sub(f(u, v + E), p)); }
    for (i = 0; i < N; i++) for (j = 0; j < N; j++) {
      u = (i + 0.5) / N; v = (j + 0.5) / N * 0.998;
      var a = Math.hypot.apply(null, span(u, v, f(u, v))) / E / E;
      sum += a; most = Math.max(most, a);
    }
    var gap = Math.sqrt(sum / N / N / n), made = 0;
    most *= 1.05;
    for (i = 0; made < n && i < n * 14; i++) {
      u = (0.5 + i * 0.7548776662) % 1; v = (0.5 + i * 0.5698402910) % 1 * 0.998;
      var p = f(u, v), c = span(u, v, p), size = Math.hypot(c[0], c[1], c[2]);
      if (this.rnd() * most > size / E / E) continue;
      made++;
      c = mul(c, 1 / (size || 1));
      if (dot(c, sub(p, f.mid || f((u + 0.5) % 1, v))) < 0) c = mul(c, -1);
      var k = typeof color === 'function' ? color(p, c, u, v) : color;
      if (k) this.dot(p, c, k, (k[3] == null ? 1 : k[3]) * (light || 1), gap, bone, k[4] || spark);
    }
  };

  /** One side of something flat: from corner `o` along `a` and `b`. */
  Cloud.prototype.side = function (o, a, b, n, color, bone, light) {
    var face = cross(a, b), size = Math.hypot(face[0], face[1], face[2]), gap = Math.sqrt(size / n), i;
    face = mul(face, 1 / size);
    for (i = 0; i < n; i++) {
      var u = (0.5 + i * 0.7548776662) % 1, v = (0.5 + i * 0.5698402910) % 1, p = add(o, add(mul(a, u), mul(b, v)));
      var k = typeof color === 'function' ? color(p, face, u, v) : color;
      if (k) this.dot(p, face, k, (k[3] == null ? 1 : k[3]) * (light || 1), gap, bone, k[4]);
    }
  };

  /** Six of them, around a middle. */
  Cloud.prototype.block = function (m, s, n, color, bone, light) {
    var x = s[0] / 2, y = s[1] / 2, z = s[2] / 2, all = 2 * (s[0] * s[1] + s[1] * s[2] + s[0] * s[2]), me = this;
    function one(o, a, b, size) { me.side(add(m, o), a, b, Math.max(4, Math.round(n * size / all)), color, bone, light); }
    one([-x, -y, z], [s[0], 0, 0], [0, s[1], 0], s[0] * s[1]); one([x, -y, -z], [-s[0], 0, 0], [0, s[1], 0], s[0] * s[1]);
    one([x, -y, z], [0, 0, -s[2]], [0, s[1], 0], s[2] * s[1]); one([-x, -y, -z], [0, 0, s[2]], [0, s[1], 0], s[2] * s[1]);
    one([-x, y, z], [s[0], 0, 0], [0, 0, -s[2]], s[0] * s[2]); one([-x, -y, -z], [s[0], 0, 0], [0, 0, s[2]], s[0] * s[2]);
  };

  /** A body by its cross-sections: y, where its middle is in x and z, how wide it is in x and z. */
  function loft(rings) {
    var n = rings.length - 1;
    function at(v, k) {
      var i = Math.min(n - 1, Math.floor(v * n)), t = v * n - i;
      var a = rings[Math.max(0, i - 1)][k], b = rings[i][k], c = rings[i + 1][k], d = rings[Math.min(n, i + 2)][k];
      return b + 0.5 * t * (c - a + t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a)));
    }
    return function (u, v) {
      var a = u * 2 * PI;
      return [at(v, 1) + Math.cos(a) * Math.max(0.0005, at(v, 3)), at(v, 0), at(v, 2) + Math.sin(a) * Math.max(0.0005, at(v, 4))];
    };
  }
  function round(y, r0, r1, long) { // a limb that hangs down from y
    return loft([[y + r0 * 0.9, 0, 0, r0 * 0.3, r0 * 0.3], [y + r0 * 0.4, 0, 0, r0 * 0.9, r0 * 0.9], [y, 0, 0, r0, r0], [y - long * 0.35, 0, 0, mix(r0, r1, 0.25), mix(r0, r1, 0.25)],
      [y - long * 0.7, 0, 0, mix(r0, r1, 0.75), mix(r0, r1, 0.75)], [y - long, 0, 0, r1, r1], [y - long - r1 * 0.5, 0, 0, r1 * 0.8, r1 * 0.8], [y - long - r1, 0, 0, r1 * 0.2, r1 * 0.2]]);
  }
  function tube(path, r0, r1) { // bent, through three points
    return function (u, v) {
      var a = mix3(path[0], path[1], v), b = mix3(path[1], path[2], v), p = mix3(a, b, v), d = unit(sub(b, a));
      var x = unit(cross(d, Math.abs(d[2]) > 0.8 ? [1, 0, 0] : [0, 0, 1])), y = cross(d, x), k = u * 2 * PI, e = Math.min(1, Math.sqrt(Math.min(v, 1 - v) * 7 + 0.001)), r = mix(r0, r1, v) * e;
      return add(p, add(mul(x, Math.cos(k) * r), mul(y, Math.sin(k) * r)));
    };
  }

  // ---- The tower ----

  /** Half as wide as the tower is at the height h, 0..1. */
  function girth(h) { return 0.193 * Math.exp(-3.15 * h) * TALL + 0.1; }

  function buildTower(c) {
    var GOLD = rgb('FFA832'), PALE = rgb('FFE0A0'), DEEP = rgb('E8701C'), SPLIT = 0.36, r = c.rnd;
    function at(x, h, z) { return [x, h * TALL, z]; }
    function leg(h) { return h < SPLIT ? mix(0.42, 0.62, h / SPLIT) * girth(h) : girth(h); } // how thick one leg is
    var i, j, h, sx, sz, steps = [];
    for (i = 0; i <= 24; i++) steps.push(SPLIT * i / 24);
    for (sx = -1; sx < 2; sx += 2) for (sz = -1; sz < 2; sz += 2) {
      var corner = function (h, x, z) { var g = girth(h), l = leg(h); return at(sx * (g - x * l), h, sz * (g - z * l)); };
      [[0, 0, 420, PALE, 1.5], [1, 0, 330, GOLD, 1.25], [0, 1, 330, GOLD, 1.25], [1, 1, 240, GOLD, 0.8]].forEach(function (q) {
        c.line(steps.map(function (h) { return corner(h, q[0], q[1]); }), q[2], q[3], q[4], 0.30, 0.10, 0.5);
      });
      for (i = 0; i < 15; i++) {
        var a = SPLIT * Math.pow(i / 15, 0.9), b = SPLIT * Math.pow((i + 1) / 15, 0.9);
        [[[0, 0], [1, 0]], [[0, 0], [0, 1]], [[1, 1], [1, 0]], [[1, 1], [0, 1]]].forEach(function (f, k) {
          var n = k < 2 ? 22 : 12, l = k < 2 ? 1.0 : 0.6;
          c.line([corner(a, f[0][0], f[0][1]), corner(b, f[1][0], f[1][1])], n, r() < 0.4 ? DEEP : GOLD, l, 0.25, 0.06, 0.4);
          c.line([corner(a, f[1][0], f[1][1]), corner(b, f[0][0], f[0][1])], n, r() < 0.4 ? DEEP : GOLD, l, 0.25, 0.06, 0.4);
          c.line([corner(a, f[0][0], f[0][1]), corner(a, f[1][0], f[1][1])], n >> 1, GOLD, l, 0.25, 0.06);
        });
      }
    }
    // One piece from there on.
    var TOP = 0.86, up = [];
    for (i = 0; i <= 26; i++) up.push(SPLIT + (TOP - SPLIT) * i / 26);
    for (sx = -1; sx < 2; sx += 2) for (sz = -1; sz < 2; sz += 2) c.line(up.map(function (h) { return at(sx * girth(h), h, sz * girth(h)); }), 380, PALE, 1.5, 0.28, 0.08, 0.5);
    for (i = 0; i < 26; i++) {
      var g0 = girth(up[i]), g1 = girth(up[i + 1]), n = Math.round(8 + g0 * 3.2);
      for (j = 0; j < 4; j++) {
        var m = [[1, 0, 0, 1], [0, 1, -1, 0], [-1, 0, 0, -1], [0, -1, 1, 0]][j];
        var P = function (s, g, h) { return at(m[0] * g + m[2] * s * g, h, m[1] * g + m[3] * s * g); };
        c.line([P(-1, g0, up[i]), P(1, g1, up[i + 1])], n, GOLD, 0.95, 0.24, 0.05, 0.4);
        c.line([P(1, g0, up[i]), P(-1, g1, up[i + 1])], n, GOLD, 0.95, 0.24, 0.05, 0.4);
        c.line([P(0, g0, up[i]), P(0, g1, up[i + 1])], 5, DEEP, 0.8, 0.24, 0.05);
      }
    }
    // Its floors.
    [[0.172, 1.17, 430], [0.186, 1.22, 430], [0.200, 1.17, 300], [0.352, 1.30, 260], [0.366, 1.36, 260], [0.380, 1.28, 180], [0.855, 2.2, 110], [0.868, 2.5, 110], [0.884, 1.8, 80]].forEach(function (f) {
      var g = girth(f[0]) * f[1], y = f[0];
      c.line([at(-g, y, -g), at(g, y, -g), at(g, y, g), at(-g, y, g), at(-g, y, -g)], f[2], PALE, 1.6, 0.30, 0.14, 0.6);
    });
    // The arches under the first floor.
    for (j = 0; j < 4; j++) {
      var arch = [], turn = turnY(j * PI / 2), wide = girth(0.02) - leg(0.02) * 0.8;
      for (i = 0; i <= 24; i++) { h = PI * i / 24; arch.push(put(turn, [Math.cos(h) * wide, (0.035 + 0.118 * Math.sin(h)) * TALL, girth(0.035 + 0.118 * Math.sin(h)) * 0.98])); }
      c.line(arch, 300, PALE, 1.4, 0.28, 0.1, 0.4);
      c.line(arch.map(function (p) { return [p[0] * 0.94, p[1] - 0.5, p[2] * 0.97]; }), 190, GOLD, 0.9, 0.24, 0.1);
    }
    c.line([at(0, 0.88, 0), at(0, 1, 0)], 90, PALE, 1.8, 0.30, 0.12, 0.8);
  }

  // ---- The city ----

  /** A house: its lit windows, its roof, and its edges. */
  function house(c, x, z, w, d, h, turn, fine) {
    var r = c.rnd, WARM = [rgb('FFC46B'), rgb('FFA24A'), rgb('FFE3B0'), rgb('FFD08A')], STONE = rgb('6C5A86'), m = times(move([x, 0, z]), turnY(turn)), i, j, k;
    c.at = m;
    var floors = Math.max(2, Math.round(h / 1.25));
    for (k = 0; k < 4; k++) {
      var long = k % 2 ? d : w, deep = k % 2 ? w : d, rooms = Math.max(2, Math.round(long / 1.15)), q = turnY(k * PI / 2);
      for (i = 0; i < rooms; i++) for (j = 0; j < floors; j++) {
        if (r() < 0.42) continue;
        var p = put(q, [(i + 0.5) / rooms * long - long / 2, (j + 0.55) / floors * h, deep / 2]), col = WARM[Math.floor(r() * 4)], l = 0.5 + 1.1 * r();
        for (var s = 0; s < fine; s++) c.dot([p[0], p[1] + (s / fine - 0.3) * 0.55, p[2]], null, col, l, 0.34, 0, 0.15);
      }
      c.line([put(q, [-long / 2, h, deep / 2]), put(q, [long / 2, h, deep / 2])], Math.round(long * 1.6), STONE, 1.0, 0.24, 0.05);
      c.line([put(q, [-long / 2, h, deep / 2]), put(q, [-long / 2 * 0.8, h + 0.9, deep / 2 * 0.8]), put(q, [long / 2 * 0.8, h + 0.9, deep / 2 * 0.8])], Math.round(long * 1.5), STONE, 0.7, 0.24, 0.06);
    }
    c.at = null;
  }

  function lamp(c, x, z, high, n) {
    c.line([[x, 0, z], [x, high, z]], n, rgb('B98A4A'), 0.5, high * 0.016, high * 0.01);
    for (var i = 0; i < n; i++) {
      var a = c.rnd() * 6.28, b = Math.acos(2 * c.rnd() - 1), q = high * 0.045 * Math.sqrt(c.rnd());
      c.dot([x + Math.cos(a) * Math.sin(b) * q, high * 1.05 + Math.cos(b) * q, z + Math.sin(a) * Math.sin(b) * q], null, rgb('FFD79A'), 1.3, high * 0.02, 0, 0.2);
    }
  }

  function tree(c, x, z, h, n, leaf) {
    var r = c.rnd;
    c.line([[x, 0, z], [x, h * 0.45, z]], Math.round(n * 0.12), rgb('7A4A2A'), 0.6, 0.12, 0.1);
    for (var i = 0; i < n; i++) {
      var a = r() * 6.28, b = Math.acos(2 * r() - 1), q = h * 0.33 * Math.pow(r(), 0.4), y = Math.cos(b);
      c.dot([x + Math.cos(a) * Math.sin(b) * q, h * 0.66 + y * q * 1.1, z + Math.sin(a) * Math.sin(b) * q], null, leaf, (0.5 + 0.4 * y + 0.35 * r()), 0.26, 0, 0.5);
    }
  }

  /** What stands around the tower, in the globe already. */
  function buildPark(c) {
    var r = c.rnd, i, a, q, FLOOR = rgb('9C7BD0'), WARM = rgb('FFB964');
    for (i = 0; i < 2600; i++) { a = i * 2.39996; q = 27.6 * Math.sqrt((i + 0.5) / 2600); c.dot([Math.cos(a) * q, -0.1, Math.sin(a) * q], [0, 1, 0], [0.10, 0.06, 0.20], 1, 0.96); }
    for (i = 0; i < 5200; i++) {
      a = i * 2.39996; q = 27.4 * Math.sqrt((i + 0.5) / 5200);
      var near = Math.exp(-q * q / 190), cross_ = Math.min(Math.abs(Math.cos(a) * q), Math.abs(Math.sin(a) * q)) < 1.6;
      c.dot([Math.cos(a) * q, 0.04 + 0.12 * r(), Math.sin(a) * q], null, mix3(FLOOR, WARM, clamp(near * 1.1 + (cross_ ? 0.5 : 0), 0, 1)), 0.22 + 0.7 * near * r() + (cross_ ? 0.4 : 0), 0.34, 0, 0.1);
    }
    for (i = 0; i < 26; i++) {
      a = i / 26 * 6.2832; q = 22.4 + 2.2 * r();
      if (Math.abs(Math.sin(a * 2)) < 0.24) continue; // where the avenues are
      house(c, Math.cos(a) * q, Math.sin(a) * q, 3.6 + r(), 2.6, 3.2 + 2.4 * r(), -a + PI / 2, 3);
    }
    for (i = 0; i < 20; i++) { a = (i + 0.5) / 20 * 6.2832; q = 15.2 + 2.6 * r(); if (Math.abs(Math.sin(a * 2)) > 0.2) tree(c, Math.cos(a) * q, Math.sin(a) * q, 2.6 + 1.2 * r(), 90, i % 3 ? rgb('FF8FB8') : rgb('8FD08A')); }
    for (i = 0; i < 24; i++) { a = (i + 0.5) / 24 * 6.2832; lamp(c, Math.cos(a) * 19.4, Math.sin(a) * 19.4, 2.0, 12); }
  }

  /** All the rest, which one sees only once one is there. */
  function* buildCity(c) {
    var r = c.rnd, i, j, a, q, ORANGE = rgb('FFA040'), STREET = rgb('FFCF8A'), RIVER = rgb('7C8CFF');
    function river(x) { return 52 + 14 * Math.sin(x * 0.014 + 0.6); } // its z
    function free(x, z, room) { return !(Math.abs(x) < 9.5 + room && z < 0 && z > -132) && Math.abs(z - river(x)) > 9 + room && Math.hypot(x, z) > 30 + room; }
    for (i = 0; i < 12; i++) {
      a = (i + 0.5) / 12 * 6.2832 + 0.05;
      for (j = 0; j < 130; j++) { q = 30 + 230 * Math.pow(j / 130, 1.15); [-1, 1].forEach(function (s) { c.dot([Math.cos(a) * q - Math.sin(a) * s * 1.3, 0.7, Math.sin(a) * q + Math.cos(a) * s * 1.3], null, r() < 0.3 ? STREET : ORANGE, 1.6, 0.5, 0, 0.3); }); }
    }
    [46, 82, 126, 178, 240].forEach(function (q) { for (j = 0; j < q * 3.4; j++) { a = j / q / 3.4 * 6.2832; c.dot([Math.cos(a) * q, 0.7, Math.sin(a) * q], null, ORANGE, 1.4, 0.45, 0, 0.3); } });
    yield;
    for (i = 0; i < 2600; i++) { var x = (r() - 0.5) * 520; c.dot([x, 0.05, river(x) + (r() - 0.5) * 14], null, mix3(RIVER, STREET, Math.pow(r(), 3)), 0.35 + 0.8 * Math.pow(r(), 4), 0.45, 0, 1); }
    for (i = -2; i <= 2; i++) { x = i * 46 + 3; c.line([[x, 1.2, river(x) - 8], [x, 2.4, river(x)], [x, 1.2, river(x) + 8]], 120, STREET, 1.6, 0.4, 0.3, 0.3); }
    yield;
    // Along the avenue, house by house.
    for (i = 0; i < 14; i++) for (j = -1; j < 2; j += 2) {
      q = -30 - i * 7.6;
      house(c, j * (17.5 + r()), q, 5.6, 6.6, 6.5 + 2.4 * r(), 0, 4);
      tree(c, j * 10.6, q + 3.6, 4.2 + r(), 150, i % 2 ? rgb('FF9CC0') : rgb('FFC6D8'));
      lamp(c, j * 8.2, q, 3.3, 26);
      if (i % 5 === 4) yield;
    }
    for (i = 0; i < 620; i++) {
      a = r() * 6.2832; q = 34 + 200 * Math.pow(r(), 0.8);
      x = Math.cos(a) * q; var z = Math.sin(a) * q;
      if (free(x, z, 3)) house(c, x, z, 4.5 + 3 * r(), 4 + 2 * r(), 3.5 + 4.5 * r(), a + (r() < 0.5 ? 0 : 0.6), q < 90 ? 2 : 1);
      if (i % 90 === 89) yield;
    }
  }

  /** Where the two of them are: the ground, a heart of candles, petals, two lamps. */
  function buildSquare(c) {
    var r = c.rnd, i, a, q, STONE = rgb('B58CC8'), WARM = rgb('FFB25E'), ROSE = rgb('FF2F63');
    for (i = 0; i < 9000; i++) {
      a = i * 2.39996; q = 11 * Math.sqrt((i + 0.5) / 9000);
      var x = Math.cos(a) * q, z = Math.sin(a) * q, near = Math.exp(-q * q / 9);
      c.dot([x, 0, z], null, mix3(STONE, WARM, clamp(near * 1.3, 0, 1)), 0.10 + 0.42 * near + 0.1 * r(), 0.055, 0, 0.1);
    }
    for (i = 0; i < 64; i++) { // candles
      a = i / 64 * 6.2832; var h = HEART(a), cx = h[0] * 2.25, cz = h[1] * 1.9 - 0.15;
      for (q = 0; q < 16; q++) c.dot([cx + (r() - 0.5) * 0.035, r() * 0.075, cz + (r() - 0.5) * 0.035], null, rgb('FFD9B0'), 0.55, 0.012);
      for (q = 0; q < 20; q++) { var k = r(); c.dot([cx + (r() - 0.5) * 0.03 * (1 - k), 0.08 + k * 0.075, cz + (r() - 0.5) * 0.03 * (1 - k)], null, mix3(rgb('FFF0B0'), rgb('FF8A2A'), k), 1.5, 0.012, 0, 0.3); }
      for (q = 0; q < 14; q++) c.dot([cx + (r() - 0.5) * 0.32, 0.003, cz + (r() - 0.5) * 0.32], null, rgb('FFA04A'), 0.5, 0.02);
    }
    for (i = 0; i < 1700; i++) { do { a = r() * 2.4 - 1.2; k = r() * 2.4 - 1.1; q = a * a + k * k - 1; } while (q * q * q > a * a * k * k * k); c.dot([a * 1.85, 0.012 + 0.012 * r(), -k * 1.6], null, mix3(ROSE, rgb('FFA9C0'), r() * r()), 0.5 + 0.6 * r(), 0.026); }
    [[-2.75, 1.6], [2.75, 1.6]].forEach(function (p) { lamp(c, p[0], p[1], 3.1, 190); });
  }

  /** The outline of a heart, its tip towards +y (in the second number). */
  function HEART(a) { return [Math.pow(Math.sin(a), 3), -(13 * Math.cos(a) - 5 * Math.cos(2 * a) - 2 * Math.cos(3 * a) - Math.cos(4 * a)) / 16]; }

  // ---- The globe ----

  function buildGlass(c) {
    var ICE = rgb('6FB0FF'), RIM = rgb('EAF6FF'), i;
    c.skin(function (u, v) { var a = u * 2 * PI, b = (v - 0.5) * PI; return [GLOBE[0] + GLOBE_R * Math.cos(a) * Math.cos(b), GLOBE[1] + GLOBE_R * Math.sin(b), GLOBE[2] + GLOBE_R * Math.sin(a) * Math.cos(b)]; },
      11000, function (p) { return [ICE[0], ICE[1], ICE[2], 1]; });
    [[2.25, 0.95, 0.90, 0.055, 620], [2.05, 0.42, 0.82, 0.028, 230], [5.55, 0.42, 0.91, 0.03, 230]].forEach(function (s) {
      for (i = 0; i < s[4]; i++) { // where it catches the light
        var k = c.rnd() * 2 - 1, a = s[0] + k * s[1] / 2, q = GLOBE_R * (s[2] + s[3] * (c.rnd() - 0.5) * (1 - k * k));
        c.dot([Math.cos(a) * q, GLOBE[1] + Math.sin(a) * q, GLOBE_R * 0.36], null, RIM, 1.5 * (1 - k * k) + 0.1, 0.42);
      }
    });
    return c;
  }
  // How wide the foot of the globe is, from top to bottom.
  var FOOT = [[-3.5, 25.5], [-5, 29.5], [-7.2, 30.5], [-8.4, 28.4], [-10.5, 28.2], [-14, 29.2], [-19, 30.8], [-23, 32.6], [-24.4, 35.2], [-26.2, 36.6], [-28.6, 36.8], [-30, 35.4], [-30.2, 10]];
  var PLATE_Y = -16.6, PLATE_H = 5.4, PLATE_A = 0.86; // middle, half the height, half the angle
  function footAt(y) { for (var i = 1; i < FOOT.length; i++) if (y >= FOOT[i][0]) return mix(FOOT[i - 1][1], FOOT[i][1], (FOOT[i - 1][0] - y) / (FOOT[i - 1][0] - FOOT[i][0])); return 30; }

  function buildFoot(c, pale, word) {
    var WOOD = rgb('A8541E'), LIGHT = rgb('FFC07A'), GILT = rgb('FFD98C');
    var shape = loft(FOOT.map(function (f) { return [f[0], 0, 0, f[1], f[1]]; }));
    c.skin(function (u, v) { return shape(u + 0.25, v); }, 21000, function (p) {
      var a = Math.atan2(p[0], p[2]), y = p[1];
      var ring = Math.abs(y + 6.2) < 0.9 || Math.abs(y + 25) < 0.7 || Math.abs(y + 28.4) < 0.8;
      var in_ = Math.pow(Math.abs(a / PLATE_A), 6) + Math.pow(Math.abs((y - PLATE_Y) / PLATE_H), 6);
      if (in_ < 0.8) return null; // dark, for the name to stand out
      if (in_ < 1.25) return [pale[0], pale[1], pale[2], 2.4, 0.6];
      if (ring) return [GILT[0], GILT[1], GILT[2], 1.15, 0.5];
      var grain = 0.5 + 0.5 * Math.sin(y * 3.1 + 2.5 * Math.sin(a * 5)), k = 0.35 + 0.5 * grain;
      return [mix(WOOD[0], LIGHT[0], k * 0.6), mix(WOOD[1], LIGHT[1], k * 0.6), mix(WOOD[2], LIGHT[2], k * 0.6), 0.75];
    });
    // Snow that lies inside, where the glass meets the wood.
  }
  function buildPlate(c, text, pale) {
    var spots = letters(text, 5200, 2 * PLATE_A * 0.84 * 29.6, PLATE_H * 1.34, c.rnd);
    spots.at.forEach(function (p) {
      var y = PLATE_Y + p[1], R = footAt(y) + 0.28, a = p[0] / 30;
      c.dot([Math.sin(a) * R, y, Math.cos(a) * R], null, mix3(pale, [1, 1, 1], 0.55), 2.3, Math.max(0.2, spots.gap), 0, 0.25);
    });
  }

  // ---- Letters ----

  /** Places inside the letters of a text, `n` of them or fewer, no wider and higher than given, around the middle. */
  function letters(text, n, wide, high, rnd) {
    var canvas = document.createElement('canvas'), pen = canvas.getContext('2d', { willReadFrequently: true }), size = 150;
    // A long name of several words goes on two lines, if that makes it larger.
    var words = text.split(' '), lines = [text], font = '600 italic ' + size + 'px LoveSerif, Georgia, serif', i;
    pen.font = font;
    function long(l) { return Math.max.apply(null, l.map(function (s) { return pen.measureText(s).width; })); }
    function fits(l) { return Math.min(wide / long(l), high / (size * (0.86 * l.length + 0.12))); }
    for (i = 1; i < words.length; i++) { var two = [words.slice(0, i).join(' '), words.slice(i).join(' ')]; if (fits(two) > fits(lines) * 1.15) lines = two; }
    var w = Math.ceil(long(lines)) + 80, h = Math.ceil(size * (0.9 * lines.length + 0.75));
    canvas.width = w; canvas.height = h;
    pen.font = font; pen.fillStyle = pen.strokeStyle = '#fff'; pen.lineWidth = 3.5; pen.textAlign = 'center'; pen.textBaseline = 'alphabetic';
    lines.forEach(function (s, i) { pen.fillText(s, w / 2, size * (1.02 + 0.9 * i)); pen.strokeText(s, w / 2, size * (1.02 + 0.9 * i)); });
    var on = pen.getImageData(0, 0, w, h).data, x, y, area = 0, top = h, low = 0;
    for (y = 0; y < h; y++) for (x = 0; x < w; x++) if (on[(y * w + x) * 4 + 3] > 120) { area++; top = Math.min(top, y); low = Math.max(low, y); }
    if (!area) return { at: [[0, 0]], gap: 0.05 }; // nothing that could be seen
    var step = Math.max(1, Math.sqrt(area / n)), out = [], k = fits(lines), mid = lines.length > 1 ? (top + low) / 2 : size * 0.74;
    for (y = step / 2; y < h; y += step) for (x = step / 2; x < w; x += step) {
      var px = x + (rnd() - 0.5) * step * 0.9, py = y + (rnd() - 0.5) * step * 0.9;
      if (on[((py | 0) * w + (px | 0)) * 4 + 3] > 120) out.push([(px - w / 2) * k, (mid - py) * k]);
    }
    return { at: out, gap: step * k };
  }

  // ---- The two of them ----

  // Which bone is which.
  var TRUNK = 0, SKULL = 1, ARM = 2, FORE = 3, HAND = 4, LEG = 8, SHIN = 9, FOOTB = 10, LOOSE = 14, GIFT = 15;

  var SKIN = rgb('FFB48A');

  /** A head without eyes or a mouth: one sees them from afar, and never their faces. */
  function face(girl) {
    var k = girl ? 0.93 : 1;
    return function (u, v) {
      var a = u * 2 * PI, b = (v - 0.5) * PI, x = Math.cos(a) * Math.cos(b), y = Math.sin(b), z = Math.sin(a) * Math.cos(b), f = Math.max(0, x), low = Math.max(0, -y);
      var X = x * (0.092 + (x < 0 ? 0.010 : 0)) * (x < 0 ? 1 - 0.30 * low : 1 - 0.06 * low), Y = y * 0.122, Z = z * 0.076 * (1 - (girl ? 0.40 : 0.32) * Math.pow(low, 1.3));
      var out = (girl ? 0.018 : 0.024) * bell(z, 0.15) * (y > -0.12 ? bell(y + 0.12, 0.30) : bell(y + 0.12, 0.10)) * f * f; // nose
      out += 0.006 * bell(y - 0.24, 0.10) * f * bell(z, 0.5) - 0.007 * bell(y - 0.08, 0.10) * bell(Math.abs(z) - 0.40, 0.16) * f; // brow, eyes
      out += 0.007 * bell(y + 0.44, 0.07) * bell(z, 0.24) * f - 0.004 * bell(y + 0.58, 0.05) * bell(z, 0.3) * f + 0.007 * bell(y + 0.78, 0.13) * bell(z, 0.3) * f; // lips, chin
      var ear = 0.014 * bell(x + 0.08, 0.14) * bell(y + 0.02, 0.20) * (Math.abs(z) > 0.7 ? 1 : 0);
      return [(X + out) * k, Y * k + 0.1, (Z + Math.sign(z) * ear) * k];
    };
  }

  /** A hand that hangs down, its back towards +x. `curl` bends its fingers. */
  function buildHand(c, bone, side, color, curl, n) {
    c.skin(loft([[0.01, 0, 0, 0.017, 0.022], [-0.02, 0, 0, 0.016, 0.027], [-0.055, 0.002, 0, 0.015, 0.038], [-0.088, 0.001, 0, 0.012, 0.036], [-0.096, 0, 0, 0.005, 0.02]]), Math.round(n * 0.42), color, bone);
    for (var i = 0; i < 4; i++) {
      var z = (i - 1.5) * 0.0195, long = [0.066, 0.078, 0.074, 0.058][i], y = -0.085;
      c.skin(tube([[0, y, z], [-curl * 0.012, y - long * 0.55, z * 1.08], [-curl * 0.04, y - long * (1 - curl * 0.25), z * 1.1]], 0.0098, 0.0072), Math.round(n * 0.11), color, bone);
    }
    c.skin(tube([[0, -0.03, side * 0.028], [-0.006, -0.06, side * 0.055], [-0.014 - curl * 0.02, -0.098, side * 0.056]], 0.0115, 0.008), Math.round(n * 0.12), color, bone);
  }

  function buildMan(c) {
    var SUIT = rgb('2C4A9E'), TROUSERS = rgb('26418C'), SHIRT = rgb('FFF6EA'), HAIR = rgb('6A3A20'), SHOE = rgb('8A4A22');
    c.skin(loft([[-0.17, 0, 0, 0.02, 0.03], [-0.165, 0, 0, 0.122, 0.178], [-0.06, 0, 0, 0.120, 0.172], [0.06, 0.002, 0, 0.108, 0.155], [0.17, 0.006, 0, 0.106, 0.152], [0.30, 0.012, 0, 0.124, 0.176], [0.40, 0.006, 0, 0.116, 0.188], [0.455, 0, 0, 0.094, 0.176], [0.50, -0.004, 0, 0.066, 0.118], [0.53, -0.004, 0, 0.052, 0.06]]), 5200, function (p, n) {
      var y = p[1], z = Math.abs(p[2]), vee = (y - 0.17) * 0.21;
      if (p[0] > 0.02 && y > 0.17) {
        if (y > 0.445 && y < 0.495 && z < 0.045 && z > 0.006 + Math.abs(y - 0.47) * 0.2) return [0.75, 0.05, 0.12, 1]; // bow tie
        if (z < vee) return [SHIRT[0], SHIRT[1], SHIRT[2], 0.9];
        if (z < vee + 0.008) return [0.02, 0.03, 0.09, 1];
        if (z < vee + 0.045 && y > 0.22) return [SUIT[0] * 1.25, SUIT[1] * 1.25, SUIT[2] * 1.2, 1]; // lapel
      }
      if (p[0] > 0.05 && Math.abs(p[2]) < 0.006 && y < 0.17) return [0.02, 0.03, 0.1, 1];
      var fold = 0.85 + 0.25 * Math.sin(y * 46 + Math.sin(p[2] * 30) * 2) * bell(y - 0.1, 0.16);
      return [SUIT[0], SUIT[1], SUIT[2], fold];
    }, TRUNK);
    c.skin(loft([[0.49, 0, 0, 0.058, 0.060], [0.53, 0.004, 0, 0.052, 0.054], [0.60, 0.010, 0, 0.049, 0.051], [0.66, 0.014, 0, 0.047, 0.05]]), 700, function (p) { return p[1] < 0.53 ? [SHIRT[0], SHIRT[1], SHIRT[2], 0.95] : [SKIN[0], SKIN[1], SKIN[2], 0.8]; }, TRUNK);
    c.skin(face(false), 2900, SKIN, SKULL, 0.9);
    var bare = face(false);
    c.skin(function (u, v) { // hair
      var p = bare(u, 0.30 + 0.70 * v), x = p[0] / 0.1, y = (p[1] - 0.1) / 0.122;
      var thick = 0.010 + 0.022 * smooth(y, 0.55, 1) * (0.7 + 0.5 * smooth(x, -0.2, 0.8)) + 0.002 * Math.sin(p[2] * 210 + x * 9), k = 1 + thick / 0.1;
      return [p[0] * k, 0.1 + (p[1] - 0.1) * k, p[2] * k];
    }, 2500, function (p, n) {
      var x = p[0] / 0.1, y = (p[1] - 0.1) / 0.122, line = x > 0.1 ? mix(0.18, 0.62, smooth(x, 0.1, 0.5)) : x > -0.2 ? 0.12 : -0.42;
      if (y < line) return null;
      var shine = 0.55 + 0.45 * Math.sin(p[2] * 240 + x * 12) + 0.5 * bell(y - 0.75, 0.16);
      return [HAIR[0], HAIR[1], HAIR[2], 0.45 + 0.6 * shine];
    }, SKULL);
    [0, 1].forEach(function (s) {
      var b = s * 3, side = s ? -1 : 1, cloth = function (p) { return [SUIT[0], SUIT[1], SUIT[2], 0.9 + 0.22 * Math.sin(p[1] * 70 + p[2] * 40)]; };
      c.skin(round(0, 0.060, 0.046, 0.28), 1100, cloth, ARM + b);
      c.skin(round(0, 0.046, 0.036, 0.225), 900, cloth, FORE + b);
      c.skin(loft([[-0.215, 0, 0, 0.031, 0.031], [-0.262, 0, 0, 0.030, 0.030]]), 130, SHIRT, FORE + b);
      buildHand(c, HAND + b, side, SKIN, 0.55, 1500);
      var t = s * 3;
      c.skin(round(0, 0.088, 0.062, 0.45), 1700, function (p) { return [TROUSERS[0], TROUSERS[1], TROUSERS[2], 0.9 + (Math.abs(p[2]) < 0.006 && p[0] > 0 ? 0.5 : 0)]; }, LEG + t);
      c.skin(loft([[0.05, 0, 0, 0.02, 0.02], [0.03, 0, 0, 0.055, 0.055], [-0.02, 0, 0, 0.062, 0.062], [-0.15, -0.008, 0, 0.060, 0.058], [-0.32, 0, 0, 0.050, 0.050], [-0.42, 0, 0, 0.054, 0.052], [-0.425, 0, 0, 0.02, 0.02]]), 1400, TROUSERS, SHIN + t);
      c.skin(function (u, v) { // shoe
        var a = u * 2 * PI, x = mix(-0.075, 0.205, v), r = Math.sqrt(Math.max(0.002, 1 - Math.pow(2 * v - 1, 6))), h = mix(0.058, 0.032, smooth(v, 0.25, 0.9));
        return [x, -0.078 + h + Math.sin(a) * h * r, Math.cos(a) * (0.036 + 0.010 * Math.sin(v * 2.6)) * r];
      }, 800, function (p) { return [SHOE[0], SHOE[1], SHOE[2], p[1] < -0.068 ? 0.3 : 1.0]; }, FOOTB + t);
    });
  }

  /** The box in his hand; the ring is a cloud of its own, as it leaves the box. */
  function buildBox(c) {
    var RED = rgb('B3122E'), SATIN = rgb('FFE9E0');
    function velvet(p, n) { return [RED[0], RED[1], RED[2], 1.1]; }
    c.block([0, 0.018, 0], [0.072, 0.034, 0.078], 9000, function (p, n) { return n[1] > 0.5 ? [SATIN[0], SATIN[1], SATIN[2], 1.0 + 0.16 * Math.sin(p[2] * 400)] : velvet(p, n); }, GIFT);
    c.at = times(move([-0.036, 0.036, 0]), turnZ(0.30)); // the lid, leaning back
    c.block([-0.012, 0.037, 0], [0.022, 0.072, 0.078], 9000, function (p, n) { return n[0] > 0.5 ? [SATIN[0], SATIN[1], SATIN[2], 1.0 + 0.12 * Math.sin(p[2] * 300)] : velvet(p, n); }, GIFT);
    c.at = null;
  }

  var RING_R = 0.0165;
  function buildJewel(c) { // standing upright, seen best from +x
    var GOLD = rgb('FFC04A'), i, j;
    c.skin(function (u, v) { var a = v * 2 * PI, b = u * 2 * PI, r = RING_R + 0.0019 * Math.cos(b); return [0.0024 * Math.sin(b), r * Math.sin(a), r * Math.cos(a)]; }, 6000,
      function (p, n) { return [GOLD[0], GOLD[1], GOLD[2], 1.1, 0.4]; });
    // A cut stone: a table, a crown, a point, with facets that catch the light differently.
    var y = RING_R + 0.0095, tints = [rgb('FFFFFF'), rgb('BFE6FF'), rgb('FFE0F2'), rgb('E6FFF4'), rgb('D8D4FF')];
    var cut = loft([[y - 0.0085, 0, 0, 0.0004, 0.0004], [y - 0.0043, 0, 0, 0.0047, 0.0047], [y, 0, 0, 0.0092, 0.0092], [y + 0.0011, 0, 0, 0.0092, 0.0092], [y + 0.0036, 0, 0, 0.0060, 0.0060], [y + 0.0037, 0, 0, 0.0003, 0.0003]]);
    c.skin(cut, 5000, function (p, n) {
      var a = Math.floor((Math.atan2(p[2], p[0]) + PI) / (PI / 8)), k = (a * 7 + Math.floor(p[1] * 900)) % 5, edge = Math.abs(((Math.atan2(p[2], p[0]) + PI) / (PI / 8)) % 1 - 0.5) > 0.42;
      var t = tints[(k + 5) % 5];
      return [t[0], t[1], t[2], edge ? 2.2 : 0.55 + 0.32 * k, 1];
    });
    for (i = 0; i < 4; i++) { j = i * PI / 2 + PI / 4; c.line([[Math.cos(j) * 0.005, y - 0.006, Math.sin(j) * 0.005], [Math.cos(j) * 0.0094, y + 0.0016, Math.sin(j) * 0.0094]], 90, rgb('FFE2A0'), 1.3, 0.0005, 0.0006); }
  }

  function buildGirl(c, word) {
    var DRESS = rgb('E8143F'), LIGHT = rgb('FF6D86'), HAIR = rgb('8A4420');
    c.skin(loft([[-0.02, 0, 0, 0.10, 0.125], [0.06, 0, 0, 0.088, 0.112], [0.15, 0.003, 0, 0.076, 0.096], [0.24, 0.012, 0, 0.090, 0.108], [0.32, 0.022, 0, 0.106, 0.122], [0.375, 0.014, 0, 0.088, 0.128], [0.42, 0.002, 0, 0.066, 0.134], [0.455, -0.004, 0, 0.050, 0.100], [0.485, -0.004, 0, 0.041, 0.046], [0.56, 0.008, 0, 0.037, 0.039], [0.60, 0.012, 0, 0.037, 0.039]]), 3300, function (p) {
      var y = p[1], z = Math.abs(p[2]), edge = 0.345 + (p[0] > 0 ? 0.35 * Math.abs(z - 0.055) : -0.07);
      if (y > edge) { var k = bell(y - 0.44, 0.02) * bell(z - 0.03, 0.05) * (p[0] > 0 ? 1 : 0); return [SKIN[0], SKIN[1], SKIN[2], 0.85 - 0.25 * k]; }
      if (y > edge - 0.014) return [1, 0.75, 0.78, 1.1, 0.6];
      if (Math.abs(y - 0.15) < 0.012) return [1, 0.72, 0.6, 1.1, 0.8]; // belt
      return [DRESS[0], DRESS[1], DRESS[2], 0.9 + 0.3 * Math.sin(p[2] * 90 + y * 30), 0.25];
    }, TRUNK);
    // The skirt, in folds, longer behind.
    c.skin(function (u, v) {
      var a = u * 2 * PI, s = Math.pow(v, 0.9), y = mix(0.14, -0.885, v), r = 0.074 + 0.045 * smooth(v, 0, 0.22) + 0.40 * Math.pow(s, 1.7);
      r *= 1 + s * (0.085 * Math.sin(a * 9 + v * 2.2) + 0.05 * Math.sin(a * 5 - v * 1.5 + 1));
      var back = Math.max(0, -Math.cos(a)) * 0.30 * Math.pow(s, 2.4);
      return [Math.cos(a) * r - back, y, Math.sin(a) * r * 1.06];
    }, 9000, function (p, n, u, v) {
      var a = u * 2 * PI, fold = 0.5 + 0.5 * Math.cos(a * 9 + v * 2.2), c = mix3(DRESS, LIGHT, 0.55 * fold * fold * (0.3 + 0.7 * v));
      return v > 0.985 ? [1, 0.72, 0.7, 1.1, 0.8] : [c[0], c[1], c[2], 0.55 + 0.65 * fold, 0.35];
    }, LOOSE);
    c.skin(face(true), 2300, SKIN, SKULL, 0.9);
    var bare = face(true);
    c.skin(function (u, v) {
      var p = bare(u, 0.22 + 0.78 * v), x = p[0] / 0.1, y = (p[1] - 0.1) / 0.122, k = 1 + (0.13 + 0.05 * smooth(-x, 0, 0.8) + 0.02 * Math.sin(p[2] * 170 + y * 5)) ;
      return [p[0] * k - 0.004, 0.1 + (p[1] - 0.1) * (k + 0.02), p[2] * k];
    }, 2300, function (p) {
      var x = p[0] / 0.1, y = (p[1] - 0.1) / 0.122, line = x > 0.05 ? mix(-0.2, 0.66, smooth(x, 0.05, 0.62)) - 0.10 * Math.abs(p[2]) / 0.076 : -2;
      if (y < line) return null;
      return [HAIR[0], HAIR[1], HAIR[2], 0.55 + 0.35 * Math.sin(p[2] * 260 + y * 8) + 0.6 * bell(y - 0.62, 0.15)];
    }, SKULL);
    // Long hair down her back, and a lock in front on either side.
    c.skin(function (u, v) {
      var a = u * 2 * PI, y = mix(0.16, -0.40, v), wave = 0.018 * Math.sin(v * 9 + 0.6) * v, r = (0.55 + 0.45 * Math.sin(Math.min(1, v * 1.5 + 0.12) * PI * 0.62)) * (1 - 0.72 * Math.pow(v, 3)) * (1 + 0.07 * Math.sin(a * 11 + v * 5));
      return [-0.052 - 0.055 * smooth(v, 0.1, 0.7) + wave + Math.cos(a) * 0.056 * r, y, Math.sin(a) * 0.100 * r + 0.012 * Math.sin(v * 7)];
    }, 3600, function (p, n, u, v) { return [HAIR[0], HAIR[1], HAIR[2], 0.5 + 0.5 * Math.pow(0.5 + 0.5 * Math.sin(u * 2 * PI * 11 + v * 5), 2) + 0.55 * bell(v - 0.35, 0.12)]; }, 13);
    [-1, 1].forEach(function (s) {
      c.skin(tube([[0.025, 0.125, s * 0.070], [0.030, 0.0, s * 0.098], [0.008, -0.17, s * 0.078]], 0.018, 0.007), 420, function (p, n, u, v) { return [HAIR[0], HAIR[1], HAIR[2], 0.6 + 0.5 * Math.sin(u * 20 + v * 8)]; }, SKULL);
    });
    [0, 1].forEach(function (s) {
      var b = s * 3, side = s ? -1 : 1;
      c.skin(round(0, 0.037, 0.030, 0.255), 800, [SKIN[0], SKIN[1], SKIN[2], 0.9], ARM + b);
      c.skin(round(0, 0.030, 0.021, 0.225), 700, [SKIN[0], SKIN[1], SKIN[2], 0.9], FORE + b);
      buildHand(c, HAND + b, side, SKIN, 0.5, 1500);
    });
  }

  /** The middle and the end of an arm or a leg that reaches from `root` for `goal`, its joint pushed towards `bend`. */
  function reach(root, goal, l1, l2, bend) {
    var d = sub(goal, root), far = Math.hypot(d[0], d[1], d[2]), l = clamp(far, Math.abs(l1 - l2) + 0.01, l1 + l2 - 0.002), u = mul(d, 1 / (far || 1));
    var a = (l1 * l1 - l2 * l2 + l * l) / (2 * l), h = Math.sqrt(Math.max(0, l1 * l1 - a * a)), b = unit(sub(bend, mul(u, dot(bend, u))));
    return [add(root, add(mul(u, a), mul(b, h))), add(root, mul(u, l))];
  }
  /** What hangs down from `from` to `to`, its front towards `front`. */
  function bone(from, to, front) {
    var y = unit(sub(from, to)), z = unit(cross(front, y)), x = cross(y, z);
    return new Float32Array([x[0], x[1], x[2], 0, y[0], y[1], y[2], 0, z[0], z[1], z[2], 0, from[0], from[1], from[2], 1]);
  }

  /** All bones of somebody, from where the hips, hands and feet are. */
  function pose(o) {
    var m = [], i, trunk = chain(move(o.hips), turnY(o.turn || 0), turnZ(-(o.lean || 0))), long = o.long;
    for (i = 0; i < 16; i++) m.push(SAME);
    m[TRUNK] = trunk;
    m[SKULL] = chain(trunk, move([0.004, o.neck, 0]), turnZ(o.nod || 0), turnY(o.look || 0), turnX(o.tilt || 0));
    m[13] = chain(m[SKULL], turnZ(0.5 * -(o.nod || 0) + (o.sway || 0)));
    m[LOOSE] = chain(move(o.hips), turnY(o.turn || 0), turnZ((o.sway || 0) * 0.5));
    for (i = 0; i < 2; i++) {
      var s = i ? -1 : 1, hand = o.hands[i], from = put(trunk, [0, o.shoulder[0], s * o.shoulder[1]]), goal = hand.at, toward = hand.to, back = hand.back;
      if (hand.face) { goal = put(m[SKULL], hand.face); toward = way(m[SKULL], toward); back = way(m[SKULL], back); }
      if (hand.mix != null) { goal = mix3(hand.rest, goal, hand.mix); toward = mix3([0.05, -1, 0], toward, hand.mix); back = mix3([0.3, 0, s], back, hand.mix); }
      var b = reach(from, goal, long[0], long[1], hand.bend);
      m[ARM + i * 3] = bone(from, b[0], [1, 0.2, 0]); m[FORE + i * 3] = bone(b[0], b[1], [1, 0.2, 0]);
      m[HAND + i * 3] = bone(b[1], add(b[1], toward), back);
      if (!o.feet) continue;
      var foot = o.feet[i], hip = put(trunk, [0, -0.03, s * 0.088]), k = reach(hip, foot.at, 0.45, 0.44, foot.bend);
      m[LEG + i * 3] = bone(hip, k[0], [1, 0.3, 0]); m[SHIN + i * 3] = bone(k[0], k[1], [1, 0.3, 0]);
      m[FOOTB + i * 3] = chain(move(k[1]), turnZ(foot.turn));
    }
    return m;
  }

  /** Him: standing at 0, on one knee at 1; holding out the box at `offer`. */
  /** Both side by side with their backs to the viewer: he puts an arm around her, she leans her head on him. */
  function poseWatching(t) {
    var breath = 0.004 * Math.sin(t * 1.9), lean = 0.03 * Math.sin(t * 0.7);
    function still(at, to, back, bend) { return { rest: [0, 0, 0], at: at, to: to, back: back, bend: bend, mix: 1 }; }
    return [pose({
      hips: [0, 0.975 + breath, 0], lean: 0.05, neck: 0.60, long: [0.28, 0.25], shoulder: [0.425, 0.183], tilt: 0.13 + lean * 0.5, nod: 0.04,
      hands: [still([-0.13, 1.20, 0.47], [0.25, -0.35, 1], [-1, 0, 0.2], [-0.9, -0.5, 0.2]), still([0.33, 1.10, -0.26], [1, -0.15, 0.1], [0, 1, 0], [-0.3, -1, -0.6])],
      feet: [{ at: [0, 0.085, 0.10], bend: [1, 0, 0], turn: 0 }, { at: [0, 0.085, -0.10], bend: [1, 0, 0], turn: 0 }]
    }), pose({
      hips: [0, 0.915 + breath, 0], lean: 0.06, neck: 0.575, long: [0.255, 0.235], shoulder: [0.405, 0.132], tilt: -0.42 + lean, nod: -0.04, sway: lean,
      hands: [still([0.32, 1.09, 0.20], [1, -0.15, -0.1], [0, 1, 0], [-0.3, -1, 0.6]), still([-0.15, 1.02, -0.34], [0.2, 0, -1], [-1, 0, 0], [-0.8, -0.8, 0])]
    })];
  }

  function poseMan(t, knee, offer, show, hug) {
    var breath = 0.004 * Math.sin(t * 1.9), k = knee;
    var hips = mix3([0, 0.975 + breath, 0], [-0.07, 0.535 + breath, 0], k);
    hips[0] += 0.03 * Math.sin(PI * k);
    function hand(s) {
      var rest = add(hips, [0.05, -0.20, s * 0.25]);
      var at = hug ? [0.33, 1.13 + 0.10 * s, s * 0.14] : add(BOX, [-0.095, -0.030 + breath * 2, s * 0.036]);
      return { rest: rest, at: at, to: hug ? [0.5, 0.1, -s * 0.9] : [1, 0.10, -s * 0.22], back: hug ? [0.9, 0, s * 0.5] : [0.1, -1, s * 0.5], bend: hug ? [-0.2, -1, s * 0.9] : [-0.1, -1, s * 0.30], mix: hug ? 1 : offer };
    }
    var m = pose({
      hips: hips, lean: mix(0.02, 0.05, k) + 0.10 * Math.sin(PI * k), neck: 0.60, long: [0.28, 0.25], shoulder: [0.425, 0.183],
      nod: 0.20 * k + (hug ? -0.10 : 0), hands: [hand(1), hand(-1)], look: hug ? 0.15 : -0.10 * k,
      feet: [
        { at: mix3([-0.02, 0.085, 0.10], [-0.50, 0.135, 0.11], k), bend: mix3([1, 0, 0], [0.5, -1, 0], k), turn: mix(0, -1.15, k) },
        { at: mix3([0.02, 0.085, -0.10], [0.39, 0.085, -0.12], k), bend: [1, 0.35, 0], turn: 0 }]
    });
    m[GIFT] = chain(move(add(BOX, [0, breath * 2, 0])), turnY(-(show || 0)), move([0, 0, 0], hug ? 0.0001 : smooth(offer, 0.35, 0.8) + 0.0001));
    return m;
  }

  /** Her: her hands over her face at `shy` 1. She stands at 0 and looks towards +x, as he does. */
  function poseGirl(t, shy, hug) {
    var joy = shy * (0.5 + 0.5 * Math.sin(t * 5.2)) * 0.012, sway = 0.03 * Math.sin(t * 1.3) + joy, hips = [0.02 * shy, 0.915 + joy, 0];
    function hand(s) {
      if (hug) return { at: [0.34, 1.42 + 0.03 * s, s * 0.13], to: [0.8, 0.1, -s * 0.6], back: [0.2, 1, s * 0.4], bend: [0, -0.6, s], mix: 1, rest: [0, 0, 0] };
      return { rest: [0.07, 0.72, s * 0.27], face: [0.118, 0.030, s * 0.050], to: [-0.10, 1, -s * 0.30], back: [1, 0.05, s * 0.45], bend: [0.35, -1, s * 0.50], mix: shy };
    }
    return pose({
      hips: hips, lean: 0.03 + 0.06 * shy, neck: 0.575, long: [0.255, 0.235], shoulder: [0.405, 0.132], nod: hug ? 0.16 : -0.10 * shy, tilt: 0.07 * Math.sin(t * 1.1) * (0.3 + shy), look: hug ? -0.1 : 0.12 * Math.sin(t * 0.9) * shy,
      hands: [hand(1), hand(-1)], sway: sway
    });
  }

  // ---- The balloon ----

  var HEART_Y = 6.3, HEART_R = 3.5;
  function envelope(u, v) {
    // Blunter at its tip than a heart on paper, or it would have a keel.
    var a = u * 2 * PI, h = HEART(a), b = v * PI, k = Math.sin(b), fat = 0.60, s = Math.sin(a);
    h[0] = Math.sign(s) * Math.pow(Math.abs(s), mix(3, 1.35, smooth(-Math.cos(a), -0.1, 0.95))) * mix(1, 0.94, smooth(-Math.cos(a), -0.1, 0.5));
    return [h[0] * k * HEART_R, HEART_Y - (h[1] * k - 0.02) * HEART_R, Math.cos(b) * fat * HEART_R];
  }
  envelope.mid = [0, HEART_Y, 0];
  function stripes(p) {
    var y = (HEART_Y - p[1]) / HEART_R, w = Math.sqrt(Math.max(0.05, 1 - Math.pow((y + 0.1) / 1.14, 2))), g = Math.asin(clamp(p[0] / HEART_R / w / 1.02, -1, 1)) / PI * 11 + 0.5;
    var seam = Math.abs(g - Math.round(g)) < 0.06, red = ((Math.floor(g) % 2) + 2) % 2 === 0;
    return seam ? [1, 0.93, 0.78, 1.25, 0.5] : red ? [0.95, 0.10, 0.20, 1.0, 0.1] : [1, 0.80, 0.56, 1.05, 0.1];
  }
  function buildBalloon(c) {
    var ROPE = rgb('FFDCB0'), i, a;
    c.skin(envelope, 26000, stripes);
    for (i = 0; i < 8; i++) { a = (i + 0.5) / 8 * 2 * PI; c.line([[Math.cos(a) * 1.0, 4.1, Math.sin(a) * 0.95], [Math.cos(a) * 0.72, 1.08, Math.sin(a) * 0.52]], 110, ROPE, 0.8, 0.022, 0.008); }
    c.skin(loft([[1.06, 0, 0, 0.70, 0.52], [1.10, 0, 0, 0.77, 0.58], [1.02, 0, 0, 0.77, 0.58], [0.98, 0, 0, 0.72, 0.53], [0.5, 0, 0, 0.67, 0.49], [0.03, 0, 0, 0.60, 0.44], [0, 0, 0, 0.05, 0.05]]), 6500, function (p) {
      var a = Math.atan2(p[2], p[0]), weave = Math.sin(a * 42) * Math.sin(p[1] * 44) > 0, rim = p[1] > 0.97;
      return rim ? [1, 0.82, 0.55, 2.2, 0.3] : weave ? [1, 0.62, 0.28, 1.7] : [0.85, 0.42, 0.16, 1.0];
    });
    for (i = 0; i < 700; i++) { var k = c.rnd(); a = c.rnd() * 6.28; var q = 0.17 * (1 - k) * Math.sqrt(c.rnd()); c.dot([Math.cos(a) * q, 2.55 + k * 0.7, Math.sin(a) * q], null, mix3(rgb('FFF0B0'), rgb('FF7A20'), k), 1.4 * (1 - 0.7 * k), 0.035, 0, 0.5); }
  }

  /** Where the balloon is, `t` seconds after the name was pressed. */
  function balloonAt(t) {
    var k = Math.max(0, t - LIFT - 1.2), up = 71 * (1 - Math.exp(-Math.pow(k / 7.4, 1.7)));
    return [1.2 * Math.sin(t * 0.33) * smooth(k, 0, 4), 1.2 + up + 0.25 * Math.sin(t * 0.8), -100 + 20 * smooth(k, 1, 10)];
  }

  // ---- The camera ----

  // Time; what it looks at; from which side and how high above; how much has to fit
  // in, in width and height; how far up the picture is moved; and whether it goes
  // along with the balloon. It is at yaw 0 on the side of +z.
  var VIEWS = [
    [0, 0, 13.5, 0, 0, 0.10, 93, 136, 0.05, 0],
    [GLASS, 0, 31, 0, 0.16, 0.10, 20, 40, 0, 0],
    [2.5, 0, 33, 0, 0.85, 0.26, 26, 52, 0, 0],
    [3.7, 0, 27, -4, 2.15, 0.20, 42, 84, 0, 0],
    [MEET, 0, 1.6, -98, PI - 0.04, 0.05, 7.4, 9.4, -0.34, 0],
    [7.4, 0, 1.5, -100, PI + 0.02, 0.05, 5.8, 7.4, -0.38, 0],
    [RING, 0, 1.45, -100, PI + 0.08, 0.05, 5.0, 6.6, -0.36, 0],
    [10.1, 0, 0, 0, PI + 0.20, 0.10, 0.150, 0.22, -0.02, 0], // the ring: its place is filled in below
    [CHORUS, 0, 0, 0, PI + 0.06, 0.06, 0.092, 0.14, 0.02, 0],
    [13.4, 0, 6.1, -100, PI, -0.02, 7.5, 14, 0.17, 0],
    [LIFT, 0, 6.3, -100, PI - 0.06, -0.01, 7.1, 13.5, 0.17, 0],
    [LIFT + 2.6, 0, 4.3, 0, PI - 0.20, 0.0, 9.6, 13.5, 0, 1],
    [LIFT + 5.2, 0, 1.75, 0, PI - 0.05, 0.05, 5.0, 7.4, -0.06, 1],
    [LIFT + 7.0, 0, 1.75, 0, PI + 0.10, 0.08, 4.7, 7.0, -0.06, 1],
    [STAY, 0, 3.6, 0, PI + 0.13, 0.13, 10.0, 15.5, 0.12, 1]
  ];
  var JEWEL_AT = null;

  var COUPLE_M = times(move(COUPLE), turnY(PI + ASIDE)), SQUARE_M = times(move([0, 0, -100.1]), turnY(PI));

  /** A curve through values at given times that never goes beyond them. */
  function curve(times_, values) {
    var n = values.length, d = [], m = [], i;
    for (i = 0; i < n - 1; i++) d.push((values[i + 1] - values[i]) / (times_[i + 1] - times_[i]));
    for (i = 0; i < n; i++) m.push(i === 0 || i === n - 1 || d[i - 1] * d[i] <= 0 ? 0 : 2 * d[i - 1] * d[i] / (d[i - 1] + d[i]));
    return function (t) {
      if (t <= times_[0]) return values[0];
      if (t >= times_[n - 1]) return values[n - 1];
      for (i = 0; t > times_[i + 1]; i++);
      var h = times_[i + 1] - times_[i], k = (t - times_[i]) / h, k2 = k * k, k3 = k2 * k;
      return (2 * k3 - 3 * k2 + 1) * values[i] + (k3 - 2 * k2 + k) * h * m[i] + (3 * k2 - 2 * k3) * values[i + 1] + (k3 - k2) * h * m[i + 1];
    };
  }

  // ---- The scene ----

  function Scene(options) {
    var canvas = this.canvas = document.createElement('canvas');
    canvas.style.cssText = 'position:absolute;inset:0;width:100%;height:100%;display:block;pointer-events:none';
    var gl = this.gl = canvas.getContext('webgl2', { alpha: false, antialias: false, depth: false, powerPreference: 'high-performance' });
    if (!gl) throw new Error('no WebGL 2');
    this.options = options;
    this.fine = 1;
    this.lost = false;
    var me = this;
    canvas.addEventListener('webglcontextlost', function (e) { e.preventDefault(); me.lost = true; });
  }

  Scene.prototype.program = function (vs, fs) {
    var gl = this.gl, p = gl.createProgram();
    [[gl.VERTEX_SHADER, vs], [gl.FRAGMENT_SHADER, fs]].forEach(function (x) { var s = gl.createShader(x[0]); gl.shaderSource(s, x[1]); gl.compileShader(s); gl.attachShader(p, s); });
    gl.linkProgram(p);
    var q = { p: p, at: null, vs: vs };
    (this.programs = this.programs || []).push(q);
    return q;
  };
  Scene.prototype.check = function (q) {
    var gl = this.gl, i, n;
    if (!gl.getProgramParameter(q.p, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(q.p) + gl.getAttachedShaders(q.p).map(function (s) { return gl.getShaderInfoLog(s); }).join());
    q.at = {};
    for (i = 0, n = gl.getProgramParameter(q.p, gl.ACTIVE_UNIFORMS); i < n; i++) { var name = gl.getActiveUniform(q.p, i).name.replace('[0]', ''); q.at[name] = gl.getUniformLocation(q.p, name); }
  };

  /** Hands numbers over to the graphics card: `sizes` says how many belong together. */
  Scene.prototype.load = function (data, sizes, old) {
    var gl = this.gl, all = sizes.reduce(function (a, b) { return a + b; }), made = old || { vao: gl.createVertexArray(), buffer: gl.createBuffer() }, off = 0;
    gl.bindVertexArray(made.vao); gl.bindBuffer(gl.ARRAY_BUFFER, made.buffer); gl.bufferData(gl.ARRAY_BUFFER, data, gl.STATIC_DRAW);
    sizes.forEach(function (s, i) { gl.enableVertexAttribArray(i); gl.vertexAttribPointer(i, s, gl.FLOAT, false, all * 4, off * 4); off += s; });
    gl.bindVertexArray(null);
    made.count = data.length / all;
    return made;
  };
  /** The same for a cloud, in an order of no meaning, so that any part of it is spread over all of it. */
  Scene.prototype.cloud = function (c) {
    var d = c.data, n = c.n, r = Random(5), tmp = new Float32Array(ROOM);
    for (var i = n - 1; i > 0; i--) {
      var j = Math.floor(r() * (i + 1));
      tmp.set(d.subarray(i * ROOM, (i + 1) * ROOM)); d.copyWithin(i * ROOM, j * ROOM, (j + 1) * ROOM); d.set(tmp, j * ROOM);
    }
    return this.load(d.subarray(0, n * ROOM), [3, 3, 3, 4]);
  };

  /** Waits for the programs without holding up the page. */
  Scene.prototype.compiled = function* () {
    var gl = this.gl, busy = gl.getExtension('KHR_parallel_shader_compile'), i;
    for (i = 0; busy && i < 400 && this.programs.some(function (q) { return !gl.getProgramParameter(q.p, busy.COMPLETION_STATUS_KHR); }); i++) yield;
    for (i = 0; i < this.programs.length; i++) { this.check(this.programs[i]); if (!busy) yield; }
  };

  /** Gets everything ready bit by bit: what the cover needs comes first. */
  Scene.prototype.steps = function* () {
    var gl = this.gl, me = this, o = this.options, c, i, r = Random(21);
    this.half = gl.getExtension('EXT_color_buffer_float') || gl.getExtension('EXT_color_buffer_half_float');
    gl.getExtension('OES_texture_float_linear');
    var P = { dust: [VS_DUST, FS_DUST], solid: [VS_DUST, FS_SOLID], snow: [VS_SNOW, FS_DUST], magic: [VS_MAGIC, FS_MAGIC], fire: [VS_FIRE, FS_DUST], number: [VS_NUMBER, FS_DUST], beam: [VS_BEAM, FS_BEAM], glow: [VS_GLOW, FS_GLOW], sky: [VS_FLAT, FS_SKY], veil: [VS_FLAT, FS_VEIL], blur: [VS_FLAT, FS_BLUR], show: [VS_FLAT, FS_SHOW] };
    Object.keys(P).forEach(function (k) { me[k] = me.program(P[k][0], P[k][1]); });
    this.quad = this.load(new Float32Array([-0.5, -0.5, 0.5, -0.5, -0.5, 0.5, 0.5, 0.5]), [2]);
    this.ray = this.load(new Float32Array([0, -0.5, 1, -0.5, 0, 0.5, 1, 0.5]), [2]);
    var pale = o.pale, word = o.word;
    c = new Cloud(1); buildTower(c); this.tower = this.cloud(c); yield;
    c = new Cloud(2); buildPark(c); this.park = this.cloud(c); yield;
    c = new Cloud(3); this.glass = this.cloud(buildGlass(c)); yield;
    c = new Cloud(4); buildFoot(c, pale, word); this.foot = this.cloud(c); yield;
    c = new Cloud(5); buildPlate(c, o.name, pale); this.plate = this.cloud(c); yield;
    c = new Cloud(6);
    for (i = 0; i < 2200; i++) { // stars
      var a = r() * 6.2832, b = Math.asin(Math.pow(r(), 1.3) * 1.3 - 0.3), k = Math.pow(r(), 3);
      c.dot([Math.cos(a) * Math.cos(b) * 900, Math.sin(b) * 900, Math.sin(a) * Math.cos(b) * 900], null, mix3([0.72, 0.80, 1], [1, 0.88, 0.75], r()), 0.25 + 1.1 * k, 1.6 + 2.6 * k, 0, 0.3);
    }
    this.stars = this.cloud(c);
    var flakes = new Float32Array(SNOW * 4);
    for (i = 0; i < flakes.length; i++) flakes[i] = r();
    this.flakes = this.load(flakes, [4]);
    yield;
    for (var wait = this.compiled(); !wait.next().done;) yield;
    this.covered = true; // the globe can be shown
    yield;

    c = new Cloud(7); buildSquare(c); this.square = this.cloud(c); yield;
    c = new Cloud(8); buildMan(c); this.man = this.cloud(c); yield;
    c = new Cloud(9); buildGirl(c); this.girl = this.cloud(c); yield;
    c = new Cloud(10); buildJewel(c); this.jewel = this.cloud(c); yield;
    c = new Cloud(13); buildBox(c); this.box = this.cloud(c); yield;
    c = new Cloud(11);
    for (var more = buildCity(c); !more.next().done;) yield;
    yield;
    this.city = this.cloud(c); yield;
    c = new Cloud(12); buildBalloon(c); this.balloon = this.cloud(c); yield;

    // From the ring to the name to the balloon.
    var spots = letters(o.name, Math.round(MAGIC * 0.68), 6.5, 3.6, r), at = spots.at, magic = new Float32Array(MAGIC * 13), n = 0;
    for (i = at.length - 1; i > 0; i--) { var j = Math.floor(r() * (i + 1)), x = at[i]; at[i] = at[j]; at[j] = x; }
    for (i = 0; i < MAGIC; i++) {
      var u = r(), v = Math.acos(1 - 2 * r()) / PI, e = envelope(u, v), s = stripes(e), p = at[n % at.length], wild = i / MAGIC;
      // The first third stays wild.
      if (wild >= 0.32) n++;
      var again = n > at.length ? spots.gap : 0;
      magic.set([p[0] + (r() - 0.5) * again, p[1] + (r() - 0.5) * again, (r() - 0.5) * 0.12, e[0], e[1], e[2], s[0] * s[3], s[1] * s[3], s[2] * s[3], r(), r(), r(), wild], i * 13);
    }
    this.magicDots = this.load(magic, [3, 3, 3, 4]);
    this.magicGap = clamp(spots.gap, 0.022, 0.05);
    yield;
    var fire = [], colors = [word, [1, 0.78, 0.35], [1, 0.35, 0.5], pale, [0.55, 0.7, 1], [1, 0.5, 0.25]];
    [[-10, 6, 0, 1], [8, 24, 2.1, 0], [-3, 27, 4.0, 1], [-10, 20, 5.6, 0], [10.5, 5, 7.0, 1], [2, 23, 8.3, 0]].forEach(function (b, k) {
      for (i = 0; i < 330; i++) {
        var a = r() * 6.2832, h = HEART(a), z = 2 * r() - 1, q = Math.sqrt(1 - z * z), hearty = b[3], fill = hearty ? (i % 3 ? 1 : 0.62) : 1;
        var d = hearty ? [h[0] * fill, -h[1] * fill, (r() - 0.5) * 0.25] : [q * Math.cos(a), z, q * Math.sin(a)];
        fire.push(d[0], d[1], d[2], b[0], b[1] - 2, 0, colors[k][0], colors[k][1], colors[k][2], b[2] + 0.05 * r(), 9.6, (hearty ? 4.6 : 5.2) * (0.94 + 0.12 * r()), r());
      }
    });
    this.rockets = this.load(new Float32Array(fire), [3, 3, 3, 4]);
    yield;
    // Makes the graphics card load everything now, not in the middle of the story.
    for (i = 0; i < 6; i++) { this.draw([4, 7.5, 10.5, 12.5, 19.5, 27][i], 0, true); yield; }
    this.ready = true;
  };

  /** Pictures to draw into before they go on the screen. */
  Scene.prototype.room = function (w, h) {
    var gl = this.gl, me = this, half = this.half;
    if (this.w === w && this.h === h) return;
    (this.pictures || []).forEach(function (p) { gl.deleteTexture(p.t); gl.deleteFramebuffer(p.f); });
    if (this.deep) gl.deleteRenderbuffer(this.deep);
    this.w = w; this.h = h;
    this.deep = gl.createRenderbuffer();
    gl.bindRenderbuffer(gl.RENDERBUFFER, this.deep); gl.renderbufferStorage(gl.RENDERBUFFER, gl.DEPTH_COMPONENT24, w, h);
    this.pictures = [1, 4, 4, 16, 16].map(function (k, i) {
      var t = gl.createTexture(), f = gl.createFramebuffer(), pw = Math.max(2, Math.round(w / k)), ph = Math.max(2, Math.round(h / k));
      gl.bindTexture(gl.TEXTURE_2D, t);
      if (half) gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA16F, pw, ph, 0, gl.RGBA, gl.HALF_FLOAT, null);
      else gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA8, pw, ph, 0, gl.RGBA, gl.UNSIGNED_BYTE, null);
      [[gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]].forEach(function (x) { gl.texParameteri(gl.TEXTURE_2D, x[0], x[1]); });
      gl.bindFramebuffer(gl.FRAMEBUFFER, f); gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, t, 0);
      if (!i) gl.framebufferRenderbuffer(gl.FRAMEBUFFER, gl.DEPTH_ATTACHMENT, gl.RENDERBUFFER, me.deep);
      if (!i && half && gl.checkFramebufferStatus(gl.FRAMEBUFFER) !== gl.FRAMEBUFFER_COMPLETE) me.half = null;
      return { t: t, f: f, w: pw, h: ph };
    });
    if (half && !this.half) { this.w = 0; this.room(w, h); } // in plain colours then
  };

  Scene.prototype.use = function (q) {
    var gl = this.gl, a = q.at;
    gl.useProgram(q.p);
    if (a.uView) gl.uniformMatrix4fv(a.uView, false, this.view);
    if (a.uEye) gl.uniform3fv(a.uEye, this.eye);
    if (a.uRight) gl.uniform3fv(a.uRight, this.right);
    if (a.uUp) gl.uniform3fv(a.uUp, this.up);
    if (a.uPx) gl.uniform1f(a.uPx, this.px);
    if (a.uLeast) gl.uniform1f(a.uLeast, this.least);
    if (a.uFocus) gl.uniform2f(a.uFocus, this.far, this.lens);
    if (a.uTime) gl.uniform1f(a.uTime, this.time);
    if (a.uWord) { gl.uniform3fv(a.uWord, this.options.word); gl.uniform3fv(a.uPale, this.options.pale); }
    return a;
  };

  /** Where the camera is `t` seconds after the press. Before that, t is 0. `mood` moves the picture up. */
  Scene.prototype.look = function (t, time, aspect) {
    var tall = aspect < 1 ? 0.466 : 0.40, wide = tall * aspect, me = this, i;
    if (!this.path || this.pathFor !== aspect) {
      var when = VIEWS.map(function (v) { return v[0]; }), jewel = put(COUPLE_M, add(BOX, [0, 0.098, 0]));
      JEWEL_AT = jewel;
      this.path = [1, 2, 3, 4, 5, 6, 8, 9].map(function (k) {
        return curve(when, VIEWS.map(function (v) {
          if (v[0] > RING && v[0] <= CHORUS && k < 4) return jewel[k - 1] - (k === 2 && v[0] < 11 ? 0.03 : 0);
          return k === 6 ? Math.log(Math.max(v[6] / 2 / wide, v[7] / 2 / tall)) : v[k];
        }));
      });
      this.pathFor = aspect;
    }
    var p = this.path.map(function (f) { return f(t); }), ball = balloonAt(t), sky = smooth(t, STAY - 3, STAY + 4), steady = smooth(t, RING + 0.6, 10) * (1 - smooth(t, CHORUS, 13));
    var at = add([p[0], p[1], p[2]], mul(ball, p[7])), still = 1 - 0.75 * steady;
    var yaw = p[3] + 0.035 * still * Math.sin(time * 0.31) + 0.11 * sky * Math.sin((t - STAY) * 0.10), pitch = p[4] + 0.012 * still * Math.sin(time * 0.43), far = Math.exp(p[5]);
    var f = [-Math.sin(yaw) * Math.cos(pitch), -Math.sin(pitch), -Math.cos(yaw) * Math.cos(pitch)], eye = sub(at, mul(f, far));
    eye[1] = Math.max(eye[1], 0.12);
    var r = [Math.cos(yaw), 0, -Math.sin(yaw)], u = cross(r, f);
    var view = new Float32Array([r[0], u[0], -f[0], 0, r[1], u[1], -f[1], 0, r[2], u[2], -f[2], 0, -dot(r, eye), -dot(u, eye), dot(f, eye), 1]);
    var n = Math.max(0.02, far * 0.03), z = 1600, shift = this.shift = p[6] + this.raise;
    var lens = new Float32Array([1 / wide, 0, 0, 0, 0, 1 / tall, 0, 0, 0, -shift, (z + n) / (n - z), -1, 0, 0, 2 * z * n / (n - z), 0]);
    this.view = times(lens, view); this.eye = eye; this.right = r; this.up = u; this.to = f; this.far = far; this.tan = [wide, tall]; this.at = at;
    this.px = this.h / 2 / tall;
    this.lens = 0.0030;
  };

  /** A place `far` ahead of what is looked at, turned towards the viewer. */
  Scene.prototype.ahead = function (far) {
    var f = unit([this.to[0], 0, this.to[2]]), r = this.right, p = add(this.at, mul(f, far));
    return new Float32Array([r[0], r[1], r[2], 0, 0, 1, 0, 0, -f[0], -f[1], -f[2], 0, p[0], p[1], p[2], 1]);
  };

  /** Draws a cloud; o: bones or model, show, size, bright, part (how much of it), near. */
  Scene.prototype.paint = function (a, cloud, o) {
    var gl = this.gl, show = o.show == null ? 1 : o.show;
    if (!cloud || show <= 0.004) return;
    if (o.bones) { var all = this.bones = this.bones || new Float32Array(256); o.bones.forEach(function (m, i) { all.set(m, i * 16); }); gl.uniformMatrix4fv(a.uBones, false, all); } else gl.uniformMatrix4fv(a.uBones, false, o.model || SAME);
    gl.uniform1f(a.uShow, show);
    if (a.uSize) gl.uniform1f(a.uSize, o.size || 1);
    if (a.uBright) gl.uniform1f(a.uBright, o.bright == null ? 1 : o.bright);
    if (a.uAir) gl.uniform1f(a.uAir, o.air || 0);
    if (a.uNear) gl.uniform2f(a.uNear, o.near ? o.near[0] : -1, o.near ? o.near[1] : -0.5);
    gl.bindVertexArray(cloud.vao);
    gl.drawArrays(gl.POINTS, 0, Math.floor(cloud.count * (o.part || 1)));
  };

  Scene.prototype.light = function (a, key, color, fill, rim) {
    var gl = this.gl;
    gl.uniform3fv(a.uKey, unit(key)); gl.uniform3fv(a.uKeyC, color); gl.uniform3fv(a.uFill, fill); gl.uniform3fv(a.uRim, rim);
  };

  Scene.prototype.shine = function (at, r, color, k, star) {
    if (k <= 0.003) return;
    var gl = this.gl, a = this.use(this.glow);
    gl.uniform3fv(a.uAt, at); gl.uniform1f(a.uR, r); gl.uniform3fv(a.uC, mul(color, k)); gl.uniform1f(a.uStar, star || 0);
    gl.bindVertexArray(this.quad.vao); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
  };

  /** Draws the story as it is `t` seconds after the press, -1 before it; `time` never stops. */
  Scene.prototype.draw = function (t, time, unseen) {
    var gl = this.gl, canvas = this.canvas, dpr = Math.min(window.devicePixelRatio || 1, 2) * this.fine, o = this.options, a, i, me = this;
    var w = Math.max(2, Math.round((canvas.clientWidth || 390) * dpr)), h = Math.max(2, Math.round((canvas.clientHeight || 780) * dpr));
    if (unseen) { w = 64; h = 128; }
    if (canvas.width !== w || canvas.height !== h) { canvas.width = w; canvas.height = h; }
    this.room(w, h);
    this.time = time;
    this.least = Math.max(1.6, 1.15 * Math.min(w / 390, h / 780));
    var cover = t < 0, T = Math.max(0, t), mood = this.mood || {};
    this.raise = mood.raise || 0;
    this.look(T, time, w / h);

    var inside = smooth(T, GLASS - 0.25, GLASS + 0.35), globe = 1 - smooth(T, GLASS - 0.1, GLASS + 0.25);
    var open = smooth(T, GLASS - 0.2, GLASS + 1.3), there = smooth(T, 3.9, MEET - 0.3) * (1 - smooth(T, LIFT + 4, LIFT + 7));
    var macro = smooth(T, RING + 0.5, 10.0) * (1 - smooth(T, CHORUS, CHORUS + 0.8)), named = smooth(T, CHORUS, CHORUS + 1.2) * (1 - smooth(T, LIFT, LIFT + 1.8));
    var fly = smooth(T, LIFT + 1.5, LIFT + 2.9), dim = this.dim == null ? 1 : this.dim;
    var calm = mix(1, 0.34, named), turning = this.turned || 0;

    // Who stands how.
    var knee = smooth(T, KNEEL, KNEEL + 1.15) * (1 - smooth(T, CHORUS + 0.15, CHORUS + 0.9)), offer = smooth(T, KNEEL + 0.5, KNEEL + 1.7), shy = smooth(T, SHY, SHY + 0.75), hug = T > CHORUS + 0.5;
    var away = T < CHORUS ? 1 - smooth(T, RING + 0.15, RING + 0.5) : 1; // nobody is seen from nearby
    var man = null, girl = null;
    if (there > 0) {
      var close = hug ? smooth(T, CHORUS + 0.5, CHORUS + 1.3) : 0;
      man = poseMan(time, hug ? 0 : knee, offer, mix(0, 1.25 + ASIDE, smooth(T, RING, RING + 1.1)), hug).map(function (m) { return times(COUPLE_M, m); });
      var her = chain(COUPLE_M, move([hug ? mix(0.9, 0.42, close) : HER, 0, 0]), turnY(PI));
      girl = poseGirl(time, hug ? 0 : shy, hug).map(function (m) { return times(her, m); });
    }
    var ballM = null, both = null;
    if (T > LIFT - 1) {
      var b = balloonAt(T), face_ = PI + 0.15 * Math.sin(time * 0.4);
      ballM = chain(move(b), turnY(face_), turnZ(0.018 * Math.sin(time * 0.9)));
      if (fly > 0) both = poseWatching(time).map(function (bones, k) {
        var at = chain(ballM, move([k ? 0.20 : -0.20, 0.03, 0]), turnY(PI / 2));
        // Her skirt would stick out of the basket.
        return bones.map(function (m, i) { return times(at, k && i === LOOSE ? times(m, new Float32Array([0.42, 0, 0, 0, 0, 0.9, 0, 0, 0, 0, 0.5, 0, 0, 0, 0, 1])) : m); });
      });
    }
    var townM = times(SAME, turnY(turning));

    gl.bindFramebuffer(gl.FRAMEBUFFER, this.pictures[0].f);
    gl.viewport(0, 0, w, h);
    gl.disable(gl.BLEND); gl.disable(gl.DEPTH_TEST); gl.depthMask(true);
    gl.clear(gl.DEPTH_BUFFER_BIT);

    // The sky.
    a = this.use(this.sky);
    gl.uniform3fv(a.uTo, this.to); gl.uniform2fv(a.uTan, this.tan); gl.uniform1f(a.uShift, this.shift); gl.uniform1f(a.uOpen, open);
    gl.uniform3fv(a.uTop, add(mul(o.dark, 0.42), [0.010, 0.008, 0.040])); gl.uniform3fv(a.uLow, add(mul(o.deep, 0.30), [0.020, 0.010, 0.060])); gl.uniform3fv(a.uGround, add(mul(o.dark, 0.25), [0.006, 0.004, 0.018]));
    gl.uniform3fv(a.uWarm, mul([1, 0.42, 0.20], 0.15 * mix(1, 0.5, named))); gl.uniform1f(a.uMidY, 0.10);
    gl.bindVertexArray(this.quad.vao); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);

    // What hides other things.
    gl.enable(gl.DEPTH_TEST); gl.depthFunc(gl.LEQUAL);
    gl.enable(gl.BLEND); gl.blendFunc(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA);
    var KEY = [[-0.5, 0.75, 0.8], [1.15, 1.0, 0.85], [0.28, 0.24, 0.30], [0.9, 0.55, 0.30]];
    // Warm from the tower behind them, soft from the candles in front.
    var NIGHT = [[-0.55, 0.55, -0.9], [0.80, 0.66, 0.62], [0.28, 0.22, 0.32], [2.3, 1.4, 0.65]];
    var near = [this.far * 0.28, this.far * 0.5];
    function people() {
      me.light(a, NIGHT[0], NIGHT[1], NIGHT[2], NIGHT[3]);
      if (man) { me.paint(a, me.man, { bones: man, show: there, near: near, air: 0.7 }); me.paint(a, me.box, { bones: man, show: there, air: 0.9, size: macro > 0.05 ? 1 : 2.4, part: macro > 0.05 ? 1 : 0.17 }); me.paint(a, me.girl, { bones: girl, show: there * away, near: near, air: 0.7 }); }
      if (both) { me.paint(a, me.man, { bones: both[0], show: fly, air: 0.7 }); me.paint(a, me.girl, { bones: both[1], show: fly, air: 0.7 }); }
      if (ballM) { me.light(a, [0.5, 0.55, -0.8], [0.95, 0.85, 0.80], [0.42, 0.34, 0.36], [1.1, 0.6, 0.35]); me.paint(a, me.balloon, { model: ballM, show: fly, air: 1 }); }
    }
    a = this.use(this.solid);
    gl.uniform1f(a.uSolid, 1);
    if (globe > 0) { this.light(a, KEY[0], KEY[1], KEY[2], KEY[3]); this.paint(a, this.foot, { show: globe, air: 1 }); }
    people();
    var rise = smooth(T, 9.9, 11.2), jewelM = null;
    if (T > KNEEL + 1 && T < CHORUS + 0.3) {
      // It leaves the box and turns.
      var spin = mix(0.25, 0.25 + 2 * PI, smooth(T, 9.8, CHORUS + 0.1)), from = put(SAME, add(BOX, [0, 0.046, 0]));
      jewelM = chain(COUPLE_M, move(mix3(from, add(BOX, [0, 0.088, 0]), rise)), turnY(-mix(0, 1.25 + ASIDE, smooth(T, RING, RING + 1.1)) + spin - 0.25));
      var ringShow = smooth(offer, 0.6, 0.95) * (1 - smooth(T, CHORUS, CHORUS + 0.2));
      this.light(a, [-0.3, 0.8, -0.9], [1.5, 1.4, 1.3], [0.9, 0.85, 0.85], [1.6, 1.1, 0.6]);
      this.paint(a, this.jewel, { model: jewelM, show: ringShow, air: 0.45 });
    }

    // Light upon light.
    gl.blendFunc(gl.ONE, gl.ONE); gl.depthMask(false);
    a = this.use(this.dust);
    gl.uniform1f(a.uSolid, 0);
    this.light(a, KEY[0], KEY[1], KEY[2], KEY[3]);
    this.paint(a, this.stars, { model: move(this.eye), show: 0.9 * calm });
    var few = mix(1, 0.34, macro), strong = mix(1, 1.9, macro);
    this.paint(a, this.tower, { model: townM, show: mix(1, 0.24, named), part: few, bright: strong * mix(0.85, 1, open) });
    if (open > 0.3) this.paint(a, this.tower, { model: times(townM, new Float32Array([1, 0, 0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1])), show: 0.16 * there * mix(1, 0.4, named), part: few * 0.5 }); // wet stones
    this.paint(a, this.park, { model: townM, show: mix(1, 0.5, named), part: few });
    if (inside > 0) this.paint(a, this.city, { show: inside * mix(1, 0.5, named), part: few * clamp(this.fine, 0.5, 1), size: 1.25, bright: mix(1.5, 2.1, fly) });
    if (globe > 0) {
      this.paint(a, this.foot, { show: globe, air: 1 });
      this.paint(a, this.plate, { show: globe * (cover ? 0.92 + 0.22 * Math.sin(time * 2.6) : 1 + 2.5 * smooth(T, 0, 0.25)) });
      // Only its rim can be seen.
      this.light(a, KEY[0], [0.03, 0.03, 0.03], [0.02, 0.02, 0.02], [1.5, 1.6, 1.8]);
      this.paint(a, this.glass, { show: globe * 0.55, air: 0.8 });
    }
    if (there > 0) this.paint(a, this.square, { model: SQUARE_M, show: there * mix(1, 0.6, named), near: near });
    people();
    if (jewelM) { this.light(a, [-0.3, 0.8, -0.9], [1.5, 1.4, 1.3], [0.9, 0.85, 0.85], [1.6, 1.1, 0.6]); this.paint(a, this.jewel, { model: jewelM, show: ringShow, bright: 1.25, air: 0.45 }); }

    // The light on top of the tower.
    var top = [0, TALL * 1.0, 0], turn = time * 0.85, BEAM = [1, 0.90, 0.70], power = mix(1.5, 2.4, open) * mix(1, 0.4, named) * mix(1, 0.3, macro);
    for (i = 0; i < 2; i++) {
      a = this.use(this.beam);
      var dir = unit([Math.cos(turn + i * PI), 0.03, Math.sin(turn + i * PI)]);
      gl.uniform3fv(a.uAt, top); gl.uniform3fv(a.uWay, dir); gl.uniform1f(a.uLong, mix(74, 170, open)); gl.uniform1f(a.uWide, mix(6.5, 16, open)); gl.uniform3fv(a.uC, mul(BEAM, power));
      gl.bindVertexArray(this.ray.vao); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
      var hit = Math.pow(Math.max(0, dot(dir, unit(sub(this.eye, top)))), 18);
      this.shine(top, mix(9, 13, open) * (1 + 1.2 * hit), BEAM, (1.0 + 2.2 * hit) * mix(1, 0.4, named) * mix(1, 0.3, macro));
    }
    this.shine([0, 14, 0], 40, [1, 0.50, 0.16], 0.20 * mix(1, 0.4, named));
    if (there > 0) {
      this.shine(put(SQUARE_M, [0, 0.5, -2.2]), 3.8, [1, 0.45, 0.22], 0.34 * there * mix(1, 0.5, named));
      [-2.75, 2.75].forEach(function (x) { me.shine(put(SQUARE_M, [x, 3.25, 1.6]), 1.0, [1, 0.72, 0.38], 0.6 * there * mix(1, 0.5, named)); });
    }
    if (jewelM && T < CHORUS) {
      var stone = put(jewelM, [0, RING_R + 0.0098, 0]), glint = ringShow * (0.35 + 0.65 * Math.pow(0.5 + 0.5 * Math.sin(time * 4.3), 3)), swell = Math.pow(part(T, 10.8, CHORUS), 2.2);
      this.shine(stone, 0.05 + 0.10 * macro * (1 + swell * 2), [0.95, 0.97, 1], (0.25 + 1.0 * glint) * (macro * 0.6 + 0.3) + swell * 3, 1);
      this.shine(stone, 0.10 * (1 + swell), [1, 0.80, 0.55], 0.06 + 0.7 * swell);
    }
    if (ballM) this.shine(put(ballM, [0, 3.2, 0]), 2.6, [1, 0.55, 0.20], 0.55 * fly * (0.85 + 0.15 * Math.sin(time * 7)));
    if (fly > 0) this.shine(put(ballM, [0, HEART_Y, 0]), 9, [1, 0.25, 0.28], 0.13 * fly);

    // In the air.
    a = this.use(this.snow);
    gl.uniform4f(a.uBall, GLOBE[0], GLOBE[1], GLOBE[2], globe > 0.5 ? GLOBE_R * 0.97 : 0);
    gl.bindVertexArray(this.flakes.vao);
    if (globe > 0) {
      gl.uniform3fv(a.uMid, GLOBE); gl.uniform3f(a.uBox, 76, 76, 76); gl.uniform3f(a.uWind, 0.9, -2.6, 0.5); gl.uniform3f(a.uC, 0.95, 0.97, 1); gl.uniform3f(a.uC2, 1, 0.86, 0.62);
      gl.uniform1f(a.uSize, 0.62); gl.uniform1f(a.uShow, globe); gl.drawArrays(gl.POINTS, 0, SNOW);
    }
    var rush = smooth(T, GLASS - 0.3, GLASS) * (1 - smooth(T, 3.2, 4.6));
    if (rush > 0) { // the snow one flies through
      gl.uniform4f(a.uBall, 0, 0, 0, 0);
      gl.uniform3fv(a.uMid, this.eye); gl.uniform3f(a.uBox, 40, 40, 40); gl.uniform3f(a.uWind, 1, -3, 1); gl.uniform3f(a.uC, 1, 1, 1); gl.uniform3f(a.uC2, 1, 0.85, 0.6);
      gl.uniform1f(a.uSize, 0.24); gl.uniform1f(a.uShow, rush * 1.3); gl.drawArrays(gl.POINTS, 0, SNOW);
    }
    if (there > 0) { // petals
      gl.uniform4f(a.uBall, 0, 0, 0, 0);
      gl.uniform3f(a.uMid, 0, 3.2, -100); gl.uniform3f(a.uBox, 9, 6.6, 8); gl.uniform3f(a.uWind, 0.16, -0.30, 0.05); gl.uniform3f(a.uC, 1, 0.42, 0.56); gl.uniform3f(a.uC2, 1, 0.80, 0.55);
      gl.uniform1f(a.uSize, 0.030); gl.uniform1f(a.uShow, there * (1 - 0.6 * macro)); gl.drawArrays(gl.POINTS, 0, 620);
    }
    if (fly > 0) { // lights that rise along with the balloon
      gl.uniform4f(a.uBall, 0, 0, 0, 0);
      gl.uniform3fv(a.uMid, this.at); gl.uniform3f(a.uBox, 30, 34, 30); gl.uniform3f(a.uWind, 0.2, 0.7, 0.1); gl.uniform3f(a.uC, 1, 0.70, 0.34); gl.uniform3fv(a.uC2, o.pale);
      gl.uniform1f(a.uSize, 0.085); gl.uniform1f(a.uShow, fly); gl.drawArrays(gl.POINTS, 0, 700);
      a = this.use(this.fire);
      gl.uniformMatrix4fv(a.uModel, false, this.ahead(42)); gl.uniform1f(a.uT, T - LIFT - 4.5); gl.uniform1f(a.uSize, 0.20); gl.uniform1f(a.uShow, fly);
      gl.bindVertexArray(this.rockets.vao); gl.drawArrays(gl.POINTS, 0, this.rockets.count);
    }

    // The name.
    if (T > CHORUS && T < LIFT + 4.5) {
      gl.disable(gl.DEPTH_TEST);
      a = this.use(this.magic);
      var nameM = chain(move([0, 7.3, -100]), turnY(PI));
      gl.uniformMatrix4fv(a.uPlane, false, nameM); gl.uniformMatrix4fv(a.uBalloon, false, ballM || SAME); gl.uniform3fv(a.uFrom, JEWEL_AT);
      gl.uniform1f(a.uT, T - CHORUS); gl.uniform1f(a.uLift, T - LIFT); gl.uniform1f(a.uSize, this.magicGap * 1.5); gl.uniform1f(a.uShow, 1 - smooth(T, LIFT + 2.6, LIFT + 4.2));
      gl.bindVertexArray(this.magicDots.vao); gl.drawArrays(gl.POINTS, 0, MAGIC);
    }
    gl.disable(gl.DEPTH_TEST);
    if (dim < 0.995) {
      a = this.use(this.veil);
      gl.blendFunc(gl.ZERO, gl.SRC_COLOR); gl.uniform3f(a.uC, dim, dim, dim);
      gl.bindVertexArray(this.quad.vao); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
      gl.blendFunc(gl.ONE, gl.ONE);
    }
    this.inFront(0.10);
    var burst = T - CHORUS, flash = burst > 0 ? 1.5 * Math.exp(-burst * 3.4) : 0.5 * Math.pow(part(T, CHORUS - 0.5, CHORUS), 3);
    this.finish(flash + 0.55 * bell(T - GLASS, 0.16) * (cover ? 0 : 1));
  };

  /** What has been told with [tell], straight in front of the eye and as `high` up as that part of the picture,
   *  no larger than `most` allows on a wide screen. */
  Scene.prototype.inFront = function (high, most) {
    if (this.told && this.told.show > 0) {
      var gl = this.gl, a = this.use(this.number);
      // Straight in front of the eye.
      var k = this.far, f = this.to, r = this.right, u = this.up, mid = add(add(this.eye, mul(f, k)), mul(u, k * this.tan[1] * (high - this.shift))), s = k * Math.min(this.tan[0] / 4.9, this.tan[1] * (most || 9));
      gl.uniformMatrix4fv(a.uPlane, false, new Float32Array([r[0] * s, r[1] * s, r[2] * s, 0, u[0] * s, u[1] * s, u[2] * s, 0, -f[0] * s, -f[1] * s, -f[2] * s, 0, mid[0], mid[1], mid[2], 1]));
      gl.uniform1f(a.uT, this.told.time); gl.uniform1f(a.uShow, this.told.show); gl.uniform1f(a.uSize, this.told.gap * s * 1.1);
      gl.bindVertexArray(this.told.dots.vao); gl.drawArrays(gl.POINTS, 0, this.told.dots.count);
    }
  };

  /** The glow around what is bright, then all of it on the screen. */
  Scene.prototype.finish = function (flash) {
    var gl = this.gl, me = this, w = this.w, h = this.h, a;
    gl.disable(gl.BLEND); gl.disable(gl.DEPTH_TEST);
    var pics = this.pictures;
    a = this.use(this.blur); gl.activeTexture(gl.TEXTURE0); gl.uniform1i(a.uPic, 0); gl.uniform1f(a.uCut, 6);
    [[0, 1, 1.5, 0], [1, 2, 0, 1], [2, 1, 1, 0], [1, 2, 0, 1.4], [2, 3, 3, 0], [3, 4, 0, 1], [4, 3, 1.3, 0], [3, 4, 0, 1.6]].forEach(function (s) {
      var from = pics[s[0]], to = pics[s[1]];
      gl.bindFramebuffer(gl.FRAMEBUFFER, to.f); gl.viewport(0, 0, to.w, to.h); gl.bindTexture(gl.TEXTURE_2D, from.t);
      gl.uniform2f(a.uStep, s[2] / from.w, s[3] / from.h); gl.bindVertexArray(me.quad.vao); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
    });
    gl.bindFramebuffer(gl.FRAMEBUFFER, null); gl.viewport(0, 0, w, h);
    a = this.use(this.show);
    [[a.uPic, 0], [a.uSoft, 2], [a.uWide, 4]].forEach(function (x, i) { gl.activeTexture(gl.TEXTURE0 + i); gl.bindTexture(gl.TEXTURE_2D, pics[x[1]].t); gl.uniform1i(x[0], i); });
    gl.uniform1f(a.uFlash, flash); gl.uniform3f(a.uTint, 1, 0.86, 0.74); gl.uniform1f(a.uDim, 1);
    gl.bindVertexArray(this.quad.vao); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
    gl.bindVertexArray(null); gl.activeTexture(gl.TEXTURE0);
  };

  /** Has a number gather in front of everything, or vanish again. */
  Scene.prototype.tell = function (text) {
    var r = Random(3);
    if (!text) { if (this.told) this.told.going = true; return; }
    var spots = letters(text, NUMBER, 7.6, 3.4, r), data = new Float32Array(spots.at.length * 7);
    spots.at.forEach(function (p, i) { data.set([p[0], p[1], (r() - 0.5) * 0.1, r(), r(), r(), r()], i * 7); });
    this.told = { dots: this.load(data, [3, 4], this.told && this.told.dots), gap: clamp(spots.gap, 0.03, 0.09), time: 0, show: 1 };
  };

  // ---- For the page ----

  // Every story of this kind, by its name: its Scene, when its parts begin and when all is over,
  // how far it may go before everything is ready, and what moves before the press and after it.
  var PLACES = window.lovePlaces = {
    paris: {
      Scene: Scene, parts: PARTS, over: STAY, hold: GLASS - 0.2, // it waits at the glass if what lies behind it is not there yet
      rest: function (me, step) { me.turned += step * 0.28; },
      home: function (me) { me.goal = 0; },
      run: function (me) {
        // The avenue leads towards one side of the tower.
        if (!me.goal) { me.from = me.turned; me.goal = (Math.floor(me.turned / (PI / 2) + 0.35) + 1) * PI / 2; }
        me.turned = mix(me.from, me.goal, Math.sin(Math.min(1, me.t / 3.6) * PI / 2));
      }
    }
  };
  var scene = null, loading = null, key = null, running = 0, now = null, place = null;

  function prepare(options) {
    // Flutter loads the same file, so it need not come over the network twice.
    var made = new Promise(function (done, failed) {
      var face = new FontFace('LoveSerif', 'url(' + options.font + ')', { style: 'italic', weight: '300 700' }), s;
      face.load().then(function (f) { document.fonts.add(f); }).catch(function () {}).then(function () {
        s = new place.Scene(options);
        var steps = s.steps();
        (function step() {
          if (s.gone) return;
          try {
            // Whoever has pressed the name already is not kept waiting.
            var until = performance.now() + (now && now.t >= 0 ? 24 : 0), over;
            do over = steps.next().done; while (!over && performance.now() < until);
            if (s.covered && !scene) { scene = s; done(s); }
            if (!over) setTimeout(step, s.covered ? 10 : 2);
          } catch (e) { s.lost = true; failed(e); }
        })();
      }).catch(failed);
    });
    made.catch(function (e) { console.warn('The scene cannot be shown:', e); });
    return made;
  }

  /** Lets go of the scene, as the graphics card has little room. */
  function drop() {
    if (scene) { var x = scene.gl.getExtension('WEBGL_lose_context'); scene.gone = true; if (x) x.loseContext(); scene.canvas.remove(); }
    scene = loading = key = null;
  }

  /** Shows the cover of a story in `host`. options: { scene, name, glow, deep, dark, word, pale, font, roses }, as JSON.
   *  `tell` is called with 0 once it is there, then with the number of every part of the
   *  story that begins, from 1, with 9 when all has happened, and with -1 if it cannot be shown. */
  window.loveSceneShow = function (host, options, tell) {
    var mine = ++running, last = 0, steps = [], before = 0, coarser = true, me;
    me = now = { t: -1, time: 0, part: 0, over: false, turned: 0, mood: {}, show: 1, seen: 0 };
    if (key !== options || scene && (scene.lost || scene.gone)) drop();
    key = options;
    place = PLACES[JSON.parse(options).scene];
    if (!loading) loading = prepare(JSON.parse(options));
    var PARTS = place.parts;
    var patience = setTimeout(fail, 12000);
    function fail() { clearTimeout(patience); if (mine !== running) return; running++; drop(); tell(-1); }
    // Where frames take too long, draw more coarsely, as long as that helps.
    function watch(s, step) {
      steps.push(step);
      if (!coarser || steps.length < 24) return;
      var usual = steps.sort(function (a, b) { return a - b; })[12];
      steps = [];
      if (before && usual > before * 0.9) { s.fine /= 0.78; coarser = false; return; }
      before = 0;
      if (usual > 21) { before = usual; s.fine *= 0.78; coarser = s.fine > 0.5; }
    }
    loading.then(function (s) {
      clearTimeout(patience);
      if (mine !== running) return;
      host.appendChild(s.canvas);
      s.told = null; s.dim = 1; s.mood = { raise: 0 };
      function frame(at) {
        if (mine !== running) return;
        if (s.lost) return fail();
        requestAnimationFrame(frame);
        // However slow the frames, the story keeps its pace, as the song does. Only after
        // a pause, as when the phone was locked, does it go on from where it was.
        var paused = at - last > 700, step = !last || paused ? 0.02 : (at - last) / 1000;
        if (last && !paused && s.ready) watch(s, at - last);
        last = at;
        me.time += step;
        if (me.t < 0) place.rest(me, step);
        else {
          if (s.ready || me.t < place.hold) me.t += step;
          place.run(me, step, s);
          while (me.part < PARTS.length - 1 && me.t >= PARTS[me.part + 1]) tell(++me.part);
          if (!me.over && me.t >= place.over) { me.over = true; tell(9); }
        }
        var ease = 1 - Math.exp(-step * 3.2);
        me.seen = clamp(me.seen + (me.show ? step : -step) / 0.6, 0, 1);
        s.canvas.style.opacity = me.seen;
        if (!me.seen) return;
        s.turned = me.turned;
        s.dim = mix(s.dim, me.mood.dim == null ? 1 : me.mood.dim, ease);
        s.mood.raise = mix(s.mood.raise, me.mood.raise || 0, ease);
        if (s.told) { s.told.time += step; if (s.told.going) { s.told.show -= step / 0.6; if (s.told.show <= 0) s.told = null; } }
        if (me.mood.text && me.text !== me.mood.text && s.ready) { me.text = me.mood.text; s.tell(me.text); }
        try { s.draw(me.t, me.time); } catch (e) { console.warn(e); fail(); }
      }
      tell(0);
      requestAnimationFrame(frame);
    }).catch(fail);
  };

  /** Goes to a part of the story: -1 is the cover, 0 is when it has been pressed, 9 the end. */
  window.loveSceneGo = function (part) {
    if (!now) return;
    var PARTS = place.parts;
    now.over = part > 8;
    now.part = clamp(part, 0, PARTS.length - 1);
    now.t = part < 0 ? -1 : part > 8 ? Math.max(now.t, place.over) : PARTS[part];
    if (part < 0) { place.home(now); now.mood = {}; now.show = 1; now.text = ''; if (scene) scene.tell(''); }
  };

  /** How it looks behind what follows: { show, dim, raise, text }, as JSON. */
  window.loveSceneMood = function (mood) {
    if (!now) return;
    now.mood = JSON.parse(mood);
    now.show = now.mood.show;
    if (!now.mood.text && now.text) { now.text = ''; if (scene) scene.tell(''); }
  };

  window.loveSceneStop = function () { running++; now = null; drop(); };

  // What other scenes of particles are made with.
  window.loveKit = {
    Scene: Scene, Cloud: Cloud, Random: Random, loft: loft, tube: tube, round: round, letters: letters, curve: curve, HEART: HEART,
    buildMan: buildMan, buildGirl: buildGirl, pose: pose, LOOSE: LOOSE, SKULL: SKULL,
    shaders: { HEAD: HEAD, DOT: DOT, VS_DUST: VS_DUST, FS_DUST: FS_DUST, FS_SOLID: FS_SOLID, VS_SNOW: VS_SNOW, VS_NUMBER: VS_NUMBER, VS_GLOW: VS_GLOW, FS_GLOW: FS_GLOW, VS_FLAT: VS_FLAT, FS_SKY: FS_SKY, FS_VEIL: FS_VEIL, FS_BLUR: FS_BLUR, FS_SHOW: FS_SHOW },
    math: { clamp: clamp, mix: mix, part: part, smooth: smooth, mix3: mix3, add: add, sub: sub, mul: mul, dot: dot, cross: cross, unit: unit, bell: bell, rgb: rgb, times: times, move: move, turnX: turnX, turnY: turnY, turnZ: turnZ, chain: chain, put: put, SAME: SAME }
  };

  // For trying it out by hand.
  window.loveParisDebug = { Scene: Scene, PARTS: PARTS, now: function () { return now; } };
})();
