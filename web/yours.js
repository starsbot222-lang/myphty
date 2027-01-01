/* Two halves of a heart, a red one and a white one, made of one sentence written over and over.
 * They come from either side, leaning, and meet as the song reaches its chorus; from then on the
 * words light up as they are sung. With "yes" the white half turns red as well.
 * It is made with the tools of paris.js, which has to be loaded first.
 */
(function () {
  'use strict';
  var K = window.loveKit, M = K.math, G = K.shaders, Scene = K.Scene, Random = K.Random;
  var clamp = M.clamp, mix = M.mix, smooth = M.smooth, bell = M.bell, move = M.move, turnX = M.turnX, turnY = M.turnY, turnZ = M.turnZ, chain = M.chain, times = M.times;
  var PI = Math.PI, INWARD = 1;

  // ---- When, in seconds after the press ----

  var NEAR = 6.0, CHORUS = 11.8, WHOLE = 22.0, STAY = 30; // they see each other; they meet; it turns to show itself
  var YES = 1e5; // far away, as nobody knows when she says it
  var PARTS = [0, NEAR, CHORUS, WHOLE, YES];
  // When "I wanna be yours" is sung, measured in the song: its first word each time. The first "yours" falls on the chorus.
  var SUNG = [12.23, 14.33, 17.36, 20.92, 24.47, 28.06], AGAIN = 7.12; // and once in a while after that
  var BEAT = 0.89; // how far apart its beats are

  var LINE = 'I wanna be yours, ', HIGH = 0.071; // what it is written with, and how large
  var RINGS = [0.036, 0.121, 0.206, 0.291, 0.376]; // how far inside the edge of its half each row runs

  /** The same for one half alone, closed along the break, which is not quite straight. */
  function half(k, side) {
    var p;
    if (k < 0.74) { p = heart(k / 0.74 * 0.5); p = [-p[0], p[1]]; }
    else { var top = heart(0.5), tip = heart(0), q = (k - 0.74) / 0.26; p = [0.012 + 0.030 * Math.sin(q * PI * 3) * Math.sin(q * PI), mix(top[1], tip[1], q)]; }
    return side ? p : [-p[0], p[1]];
  }

  /** The outline of a heart from its tip over the left side and back down on the right; about 2 wide. */
  function heart(k) {
    var a = PI + k * 2 * PI, s = Math.sin(a);
    return [16 * s * s * s / 16, (13 * Math.cos(a) - 5 * Math.cos(2 * a) - 2 * Math.cos(3 * a) - Math.cos(4 * a) + 2.4) / 16];
  }

  // One point for each letter; it is turned and cut out of the sheet of letters by the shader.
  var VS_WORDS = G.HEAD + [
    'layout(location=0) in vec4 aP; layout(location=1) in vec4 aL; layout(location=2) in vec4 aR;', // place, way it runs, its number in the sentence; half, letter, how far along the ring, which ring; chance
    'uniform mat4 uView, uLeft, uRight_; uniform float uPx, uTime, uShow, uWave, uSung, uRed, uApart, uBurst, uSize; uniform vec3 uC1, uC2;',
    'out vec3 vC; out vec2 vTurn; flat out float vLetter;',
    'void main() {',
    '  float right = step(.5, aL.x); mat4 m = right > .5 ? uRight_ : uLeft; vec3 r = aR.xyz - .5;',
    '  vec3 p = vec3(aP.xy, .05 * sin(aL.w * 1.9 + uTime * .7 + aP.x * 2.)); p += .006 * sin(uTime * (1. + aR.xyz) + aR.yzx * 50.);',
    '  float loose = uApart * smoothstep(.66, 1.05, aR.w); p += loose * vec3(r.x * .5 - (right * 2. - 1.) * .25, r.y * .5, r.z * .8);', // torn along the edge where it broke
    '  p += uBurst * normalize(vec3(aP.xy, r.z + .2)) * (.10 + .22 * aR.x);',
    '  vec4 at = m * vec4(p, 1.), ahead = m * vec4(p + vec3(cos(aP.z), sin(aP.z), 0.) * .05, 1.); vec4 q = uView * at, q2 = uView * ahead;',
    '  vec2 way = normalize(q2.xy / q2.w - q.xy / q.w + 1e-5); vec2 pix = normalize((q2.xy / q2.w - q.xy / q.w) * vec2(1., uWave) + 1e-6); vTurn = pix; vLetter = aL.y;',
    '  gl_Position = q; gl_PointSize = ' + (HIGH * 1.75).toFixed(4) + ' * uSize * uPx / q.w;',
    // A light runs along the words while they are sung.
    '  float sweep = aP.x * .5 + .5 + .10 * sin(aP.y * 5. + aL.w), lit = exp(-pow((sweep - uSung) / .16, 2.) * 1.) * step(-.2, uSung);',
    '  float red = max(1. - right, smoothstep(0., .25, uRed * 1.6 - (1. - (aP.x + aP.y * .3)) * .6 - .1 * aR.y) * step(.001, uRed));',
    '  vec3 c = mix(uC2, uC1, red); float deep = .55 + .45 * sin(aL.w * 2.4 + aL.z * 9. + uTime * .5);',
    '  float middle = exp(-pow(aP.y - .02, 4.) * 900.) * smoothstep(1.02, .55, abs(aP.x)) * (1. - uApart);', // room for what is written there
    '  vC = mix(c, vec3(1.), .35 * lit) * (.44 + .50 * deep + 2.1 * lit) * (1. - .80 * middle) * uShow * (.9 + .1 * sin(uTime * (1. + 2. * aR.z) + aR.y * 40.));',
    '}'].join('\n').replace(/pow\(\(sweep - uSung\) \/ \.16, 2\.\) \* 1\./, '(sweep - uSung) * (sweep - uSung) * 39.').replace('exp(-pow(aP.y - .02, 4.) * 900.)', 'exp(-(aP.y - .02) * (aP.y - .02) * (aP.y - .02) * (aP.y - .02) * 900.)');
  var FS_WORDS = G.HEAD + [
    'in vec3 vC; in vec2 vTurn; flat in float vLetter; uniform sampler2D uSheet; uniform float uMany; out vec4 o;',
    'void main() {',
    '  vec2 d = gl_PointCoord - .5; d = vec2(d.x * vTurn.x - d.y * vTurn.y, d.x * vTurn.y + d.y * vTurn.x);',
    '  if (abs(d.x) > .49 || abs(d.y) > .49) discard;',
    '  o = vec4(vC * texture(uSheet, vec2((vLetter + d.x + .5) / uMany, d.y + .5)).r, 1.);',
    '}'].join('\n');

  // Sparks: slowly rising, or flying out when the halves meet.
  var VS_SPARK = G.HEAD + G.DOT + [
    'layout(location=0) in vec4 aR; layout(location=1) in vec4 aQ; uniform mat4 uView; uniform float uTime, uShow, uBurst; uniform vec3 uC1, uC2; out vec4 vC;',
    'void main() {',
    '  vec3 box = vec3(5., 7., 5.), p = (fract(aR.xyz + vec3(.01 * sin(uTime * .3 + aQ.x * 9.), uTime * (.010 + .018 * aQ.y), 0.)) - .5) * box; float side = smoothstep(.5, .4, abs(p.y / box.y)), lit = .5 + .5 * sin(uTime * (.6 + 2. * aQ.z) + aQ.w * 40.);',
    '  vec3 c = mix(uC1, uC2, step(.62, aQ.x)); float k = .55 * lit * lit;',
    '  if (aR.w < .45 && uBurst >= 0.) { float a = aQ.x * 6.283, b = aQ.y * 2. - 1., s = sqrt(1. - b * b), go = 1. - exp(-uBurst * (1.1 + 1.6 * aQ.z)); p = vec3(cos(a) * s * 1.1, b * 1.3, sin(a) * s) * go * (1. + 1.3 * aQ.w) - vec3(0., .08 * uBurst * uBurst, 0.); k = 1.6 * exp(-uBurst * (.55 + .6 * aQ.w)) * (.5 + .5 * sin(uTime * 14. * aQ.z + aQ.w * 50.)) * smoothstep(0., .08, uBurst); side = 1.; }',
    '  vec4 q = uView * vec4(p, 1.); vec2 d = dot_((.008 + .016 * aQ.w * aQ.w) * uPx / max(q.w, .1), q.w); gl_PointSize = d.x; gl_Position = q;',
    '  vC = vec4(c * k * side * uShow * d.y * smoothstep(.4, 1.2, q.w), 1.);',
    '}'].join('\n');

  function Yours(options) { Scene.call(this, options); this.turned = 0; }
  Yours.prototype = Object.create(Scene.prototype);

  Yours.prototype.steps = function* () {
    var gl = this.gl, me = this, r = Random(23), i, j, k;
    this.half = gl.getExtension('EXT_color_buffer_float') || gl.getExtension('EXT_color_buffer_half_float');
    gl.getExtension('OES_texture_float_linear');
    var P = { words: [VS_WORDS, FS_WORDS], spark: [VS_SPARK, G.FS_DUST], number: [G.VS_NUMBER, G.FS_DUST], glow: [G.VS_GLOW, G.FS_GLOW], sky: [G.VS_FLAT, G.FS_SKY], veil: [G.VS_FLAT, G.FS_VEIL], blur: [G.VS_FLAT, G.FS_BLUR], show: [G.VS_FLAT, G.FS_SHOW] };
    Object.keys(P).forEach(function (k) { me[k] = me.program(P[k][0], P[k][1]); });
    this.quad = this.load(new Float32Array([-0.5, -0.5, 0.5, -0.5, -0.5, 0.5, 0.5, 0.5]), [2]); yield;

    // The sheet of letters.
    var all = Array.from(new Set(LINE.replace(/ /g, ''))), S = 128, canvas = document.createElement('canvas'), pen, wide = {};
    canvas.width = S * all.length; canvas.height = S; pen = canvas.getContext('2d', { willReadFrequently: true });
    pen.fillStyle = '#000'; pen.fillRect(0, 0, canvas.width, S); pen.fillStyle = '#fff'; pen.font = '700 ' + S / 1.75 + 'px "Trebuchet MS", "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif'; pen.textAlign = 'center'; pen.textBaseline = 'alphabetic';
    all.forEach(function (c, i) { pen.fillText(c, (i + 0.5) * S, S * 0.68); wide[c] = pen.measureText(c).width / (S / 1.75); });
    wide[' '] = 0.30;
    this.many = all.length; this.sheet = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, this.sheet);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, canvas); gl.generateMipmap(gl.TEXTURE_2D);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE); yield;

    // The sentence along one heart within another, letter by letter.
    var out = [], N = 560, edge = [];
    var raw = [], run = [0]; for (i = 0; i <= 2400; i++) { raw.push(half(i / 2400, 1)); if (i) run.push(run[i - 1] + Math.hypot(raw[i][0] - raw[i - 1][0], raw[i][1] - raw[i - 1][1])); }
    for (i = 0, j = 1; i < N; i++) { var s = i / N * run[2400]; while (run[j] < s) j++; k = (s - run[j - 1]) / (run[j] - run[j - 1] || 1); edge.push([mix(raw[j - 1][0], raw[j][0], k), mix(raw[j - 1][1], raw[j][1], k)]); } // evenly
    var inside = function (x, y) { var c = false; for (var i = 0, j = N - 1; i < N; j = i++) { var a = edge[i], b = edge[j]; if ((a[1] > y) !== (b[1] > y) && x < (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]) + a[0]) c = !c; } return c; };
    RINGS.forEach(function (deep, ring) {
      // Each row keeps its distance from the edge all along, so that no two of them ever touch.
      var at = [];
      for (i = 0; i < N; i++) {
        var a = edge[(i + N - 2) % N], b = edge[(i + 2) % N], l = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1, x = edge[i][0] - (b[1] - a[1]) / l * deep * INWARD, y = edge[i][1] + (b[0] - a[0]) / l * deep * INWARD, near = 9;
        for (j = 0; j < N; j++) near = Math.min(near, Math.hypot(edge[j][0] - x, edge[j][1] - y));
        if (near > deep - 0.004 && inside(x, y)) at.push([x, y]);
      }
      if (at.length < 40) return;
      for (var side = 0; side < 2; side++) {
        var path = side ? at.slice().reverse() : at.map(function (p) { return [-p[0], p[1]]; }), L = path.length, far = [0]; // both are read from left to right
        for (i = 1; i <= L; i++) far.push(far[i - 1] + Math.hypot(path[i % L][0] - path[i - 1][0], path[i % L][1] - path[i - 1][1]));
        var long = 0; for (i = 0; i < LINE.length; i++) long += wide[LINE[i]] * HIGH * 1.08 + 0.006;
        var many = Math.max(1, Math.round(far[L] / long)), fit = far[L] / (many * long), d = r() * long, c = 0; // the sentence fits a whole number of times
        for (i = 0; i < many * LINE.length; i++, c = i % LINE.length) {
          var ch = LINE[c], w = (wide[ch] * HIGH * 1.08 + 0.006) * fit, mid = (d + w / 2) % far[L]; d += w; if (ch === ' ') continue;
          for (j = 1; j < L && far[j] < mid;) j++;
          var n = (mid - far[j - 1]) / (far[j] - far[j - 1] || 1), p = path[j - 1], q = path[j % L], p0 = path[(j - 6 + L) % L], p1 = path[(j + 5) % L];
          out.push(mix(p[0], q[0], n), mix(p[1], q[1], n), Math.atan2(p1[1] - p0[1], p1[0] - p0[0]), c, side, all.indexOf(ch), mid / far[L], ring, r(), r(), r(), 0.45 * r() + 0.62 * clamp(1 - Math.abs(mix(p[0], q[0], n)) * 5, 0, 1));
        }
      }
    });
    this.letters_ = this.load(new Float32Array(out), [4, 4, 4]);
    var v = new Float32Array(2600 * 8); for (i = 0; i < v.length; i++) v[i] = r();
    this.sparks = this.load(v, [4, 4]); yield;
    for (var wait = this.compiled(); !wait.next().done;) yield;
    for (i = 0; i < 2; i++) { this.draw([1, 13][i], 0, true); yield; }
    this.covered = true; this.ready = true;
  };

  /** Where a half is: how far from its place, how much it leans, how near it is. */
  function place(side, T, time, yes) {
    var s = side ? 1 : -1, k = smooth(T, 0, CHORUS), come = Math.pow(clamp(T / CHORUS, 0, 1), 1.5); // slowly at first, then drawn to each other
    var last = smooth(T, CHORUS - 1.5, CHORUS), gone = 1 - mix(come * 0.82, 1, last * last);
    var lean = gone * (0.30 + 0.06 * Math.sin(time * 0.8 + side * 2)) * s, x = s * gone * 0.50, y = gone * (s * 0.72 + 0.05 * Math.sin(time * 0.9 + side * 2.4));
    var hit = T > CHORUS ? Math.exp(-(T - CHORUS) * 3) * Math.sin((T - CHORUS) * 11) : 0; // it trembles as they meet
    return chain(move([x + s * 0.035 * Math.max(0, hit), y, -0.7 * gone]), turnZ(-lean + s * 0.05 * hit), turnY(s * gone * 0.35), turnX(0.10 * gone * Math.sin(time * 0.6)));
  }

  Yours.prototype.draw = function (t, time, unseen) {
    var gl = this.gl, canvas = this.canvas, dpr = Math.min(window.devicePixelRatio || 1, 2) * this.fine, a, i;
    var w = Math.max(2, Math.round((canvas.clientWidth || 390) * dpr)), h = Math.max(2, Math.round((canvas.clientHeight || 780) * dpr));
    if (unseen) { w = 64; h = 128; }
    if (canvas.width !== w || canvas.height !== h) { canvas.width = w; canvas.height = h; }
    this.room(w, h);
    this.time = time; this.least = Math.max(1.4, Math.min(w / 390, h / 780)); this.raise = (this.mood || {}).raise || 0;
    var yes = t >= YES ? t - YES : -1, T = yes >= 0 ? STAY : t < 0 ? 0 : t, met = T - CHORUS;
    // The heart is always as wide as there is room for.
    var tall = 0.42, wide = tall * w / h, far = Math.max(1.16 / wide, 1.45 / tall), shift = 0.08 + this.raise * 0.6, n = 0.2, z = 60;
    var view = new Float32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, -far, 1]);
    this.view = times(new Float32Array([1 / wide, 0, 0, 0, 0, 1 / tall, 0, 0, 0, -shift, (z + n) / (n - z), -1, 0, 0, 2 * z * n / (n - z), 0]), view);
    this.shift = shift; this.eye = [0, 0, far]; this.right = [1, 0, 0]; this.up = [0, 1, 0]; this.to = [0, 0, -1]; this.tan = [wide, tall]; this.far = far; this.lens = 0.02; this.at = [0, 0, 0]; this.px = h / 2 / tall;

    var beat = met > 0 ? met % BEAT / BEAT : 1, pulse = met > 0 ? Math.exp(-beat * 5) * (yes >= 0 ? 1.5 : 1) : 0;
    var size = 1 + 0.030 * pulse + 0.05 * Math.exp(-Math.max(0, met) * 2.5) * (met > 0 ? 1 : 0), sway = met > 0 ? smooth(met, 1, 4) : 0;
    var whole = chain(move([0, 0, 0], size), turnY(sway * 0.26 * Math.sin(time * 0.7)), turnX(sway * 0.07 * Math.sin(time * 0.53)), turnZ(sway * 0.035 * Math.sin(time * 0.41)));
    var sung = -1; for (i = 0; i < SUNG.length; i++) if (T >= SUNG[i] - 0.15 && yes < 0) sung = ((i === SUNG.length - 1 ? (T - SUNG[i]) % AGAIN : T - SUNG[i]) + 0.15) / (i < 2 ? 1.7 : 2.3) * 1.5 - 0.2;
    if (yes >= 0) sung = (yes % 2.4) / 2.4 * 1.9 - 0.3;
    if (sung > 1.5) sung = -1;

    gl.bindFramebuffer(gl.FRAMEBUFFER, this.pictures[0].f); gl.viewport(0, 0, w, h); gl.disable(gl.BLEND); gl.disable(gl.DEPTH_TEST);
    a = this.use(this.sky); var warm = smooth(T, 2, CHORUS) * 0.7 + 0.3 + 0.25 * pulse;
    gl.uniform3fv(a.uTo, this.to); gl.uniform2fv(a.uTan, this.tan); gl.uniform1f(a.uShift, 0); gl.uniform1f(a.uOpen, 0); gl.uniform1f(a.uMidY, shift); gl.uniform3f(a.uTop, 0.014, 0.004, 0.007); gl.uniform3f(a.uLow, 0.075 * warm, 0.010 * warm, 0.016 * warm); gl.uniform3f(a.uGround, 0, 0, 0); gl.uniform3f(a.uWarm, 0, 0, 0);
    gl.bindVertexArray(this.quad.vao); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
    gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE);

    var left = times(whole, place(0, T, time)), right = times(whole, place(1, T, time)), red = [1, 0.085, 0.105], white = [0.92, 0.86, 0.80];
    this.shine([left[12] - 0.35, left[13] + 0.1, left[14] - 0.3], 1.9, [1, 0.10, 0.12], 0.20 + 0.16 * pulse);
    this.shine([right[12] + 0.35, right[13] + 0.1, right[14] - 0.3], 1.9, yes >= 0 ? [1, mix(0.8, 0.1, smooth(yes, 0, 2)), mix(0.72, 0.12, smooth(yes, 0, 2))] : [1, 0.80, 0.72], 0.09 + 0.07 * pulse + (yes >= 0 ? 0.11 * smooth(yes, 0, 2) : 0));
    a = this.use(this.spark); gl.uniform1f(a.uShow, 1); gl.uniform1f(a.uBurst, yes >= 0 ? yes - 0.9 : met > 0 ? met : -1); gl.uniform3fv(a.uC1, red); gl.uniform3fv(a.uC2, [1, 0.8, 0.66]);
    gl.bindVertexArray(this.sparks.vao); gl.drawArrays(gl.POINTS, 0, this.sparks.count);

    a = this.use(this.words); gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, this.sheet); gl.uniform1i(a.uSheet, 0); gl.uniform1f(a.uMany, this.many);
    gl.uniformMatrix4fv(a.uLeft, false, left); gl.uniformMatrix4fv(a.uRight_, false, right); gl.uniform1f(a.uShow, 1.25 + 0.35 * pulse + 0.9 * Math.exp(-Math.abs(met) * 3)); gl.uniform1f(a.uWave, tall && h / w); gl.uniform1f(a.uSung, sung);
    gl.uniform1f(a.uRed, yes >= 0 ? clamp((yes - 0.1) / 1.6, 0, 1) : 0); gl.uniform1f(a.uApart, 1 - smooth(T, CHORUS - 2, CHORUS)); gl.uniform1f(a.uBurst, met > 0 ? 0.5 * Math.exp(-met * 2.2) * Math.min(1, met * 12) : 0); gl.uniform1f(a.uSize, size); gl.uniform3fv(a.uC1, red); gl.uniform3fv(a.uC2, white);
    gl.bindVertexArray(this.letters_.vao); gl.drawArrays(gl.POINTS, 0, this.letters_.count);

    var dim = this.dim == null ? 1 : this.dim;
    if (dim < 0.995) { a = this.use(this.veil); gl.blendFunc(gl.ZERO, gl.SRC_COLOR); gl.uniform3f(a.uC, dim, dim, dim); gl.bindVertexArray(this.quad.vao); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4); gl.blendFunc(gl.ONE, gl.ONE); }
    this.inFront(0.26, 0.12);
    this.finish(met > 0 ? 0.022 * Math.exp(-met * 3.2) * (yes < 0 ? 1 : 0) : 0);
  };

  window.lovePlaces.yours = {
    Scene: Yours, parts: PARTS, over: STAY, hold: 1e9, // it never waits, as the words have to keep up with the song
    rest: function () {}, home: function () {}, run: function () {}
  };
})();
