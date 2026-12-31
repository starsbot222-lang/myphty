// The music and the microphone of a birthday: see lib/love/party_bridge_web.dart.
(function () {
  var files = { quiet: 'music/birthday.m4a', merry: 'music/party.m4a' };
  var audio, urls = {}, now = 'quiet', playing = false, listening = false;

  function load() {
    if (audio) return;
    audio = new Audio();
    audio.loop = true;
    audio.preload = 'auto';
    // Held in memory, so that the change comes without a pause.
    Object.keys(files).forEach(function (name) {
      fetch(files[name]).then(function (r) {
        if (!r.ok) throw new Error(r.status);
        return r.blob();
      }).then(function (blob) {
        urls[name] = URL.createObjectURL(new Blob([blob], { type: 'audio/mp4' }));
        if (!audio.src && name === now) audio.src = urls[name];
      }).catch(function () {});
    });
    document.addEventListener('visibilitychange', function () {
      if (document.hidden) {
        audio.pause();
        deafen(); // nobody blows at a page they do not see
      } else if (playing) play();
    });
  }

  function play() {
    if (listening) return;
    var src = urls[now] || files[now];
    if (audio.src !== src && audio.src !== new URL(src, document.baseURI).href) audio.src = src;
    var p = audio.play();
    // Some browsers only allow sound from the click that ends the tap.
    if (p) p.catch(function () {
      document.addEventListener('click', function () { if (playing && !listening) audio.play().catch(function () {}); }, { once: true });
    });
  }

  window.partyLoad = load;
  window.partyPlay = function (on) {
    load();
    playing = on;
    if (on) play(); else audio.pause();
  };
  window.partyCheer = function (on) {
    load();
    now = on ? 'merry' : 'quiet';
    if (playing) play();
  };

  // The microphone

  var context, stream, ear, waves, floor, since, level = 0, at = 0, lasting = 0;

  function deafen() {
    if (stream) stream.getTracks().forEach(function (t) { t.stop(); });
    if (context) context.close().catch(function () {});
    stream = context = ear = null;
    level = 0;
    if (!listening) return;
    listening = false;
    if (playing && !document.hidden) play();
  }

  window.partyListen = function () {
    var Context = window.AudioContext || window.webkitAudioContext;
    if (!Context || !navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) return Promise.resolve(false);
    listening = true;
    if (audio) audio.pause(); // or it would hear the music
    context = new Context(); // during the tap, or iPhones keep it silent
    var mine = context;
    // A breath is noise, which is just what these would take away.
    return navigator.mediaDevices.getUserMedia({
      audio: { echoCancellation: false, noiseSuppression: false, autoGainControl: false }
    }).then(function (got) {
      if (context !== mine) { // given up on in the meantime
        got.getTracks().forEach(function (t) { t.stop(); });
        return false;
      }
      stream = got;
      ear = context.createAnalyser();
      ear.fftSize = 2048;
      waves = new Float32Array(ear.fftSize);
      context.createMediaStreamSource(got).connect(ear);
      floor = 0.01;
      since = performance.now();
      return Promise.resolve(context.resume()).then(function () { return true; });
    }).catch(function () {
      deafen();
      return false;
    });
  };

  // Breath roars: loud, and at once in all of its waves, unlike a voice, whose
  // waves repeat.
  window.partyBreath = function () {
    if (!ear) return 0;
    var t = performance.now();
    if (t - at < 30) return level;
    at = t;
    ear.getFloatTimeDomainData(waves);
    var n = waves.length, sum = 0, mean = 0, i;
    for (i = 0; i < n; i++) mean += waves[i] / n;
    for (i = 0; i < n; i++) sum += (waves[i] - mean) * (waves[i] - mean);
    var loud = Math.sqrt(sum / n);
    // How quiet it is otherwise: listened to for a moment first, then a loud room
    // still raises it slowly, which a breath is too short to do.
    if (loud < floor) floor += (loud - floor) * 0.2;
    else floor += (Math.min(loud, 0.03) - floor) * (t - since < 400 ? 0.15 : 0.003);
    if (t - since < 400) return level = 0;
    // The slightest breath will do.
    var least = Math.max(0.009, floor * 1.8), hard = loud <= least ? 0 : Math.min(1, 0.4 + (loud - least) / 0.05);
    if (hard && tone() > 0.75) hard = 0;
    // A breath goes on; what only flashes by is part of a word or a click.
    lasting = hard ? lasting + 1 : 0;
    return level = lasting > 2 ? hard : 0;
  };

  // How well the waves match themselves a period later, for the pitches of a
  // voice. Slow rumbling waves match right away, so they first have to stop.
  function tone() {
    var rate = context.sampleRate, best = 0, n = waves.length >> 1, parted = false;
    for (var lag = 8; lag < Math.min(n, rate / 90); lag += 2) {
      var both = 0, a = 0, b = 0;
      for (var i = 0; i < n; i += 3) {
        both += waves[i] * waves[i + lag];
        a += waves[i] * waves[i];
        b += waves[i + lag] * waves[i + lag];
      }
      var k = both / Math.sqrt(a * b || 1);
      if (k < 0.5) parted = true;
      if (parted && k > best) best = k;
    }
    return best;
  }

  window.partyDeafen = deafen;
})();
