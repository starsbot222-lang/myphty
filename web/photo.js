// Lets one choose a photo and reads its pixels for lib/love/portrait.dart, no
// more than `most` along the longer side. It is not sent anywhere. Gives null for
// what is no picture, and nothing at all if one changes one's mind.
window.lovePickPhoto = function (most) {
  return new Promise(function (done) {
    var input = document.createElement('input');
    input.type = 'file';
    input.accept = 'image/*';
    input.style.display = 'none';
    input.oncancel = function () { input.remove(); };
    input.onchange = function () {
      var file = input.files[0];
      input.remove();
      if (!file) return;
      var image = new Image(), url = URL.createObjectURL(file);
      function end(read) {
        URL.revokeObjectURL(url);
        done(read);
      }
      image.onerror = function () { end(null); };
      image.onload = function () {
        try {
          // The browser has turned it the right way up by now.
          var wide = image.naturalWidth, high = image.naturalHeight, k = Math.min(1, most / Math.max(wide, high));
          var canvas = document.createElement('canvas');
          canvas.width = Math.max(1, Math.round(wide * k));
          canvas.height = Math.max(1, Math.round(high * k));
          var pen = canvas.getContext('2d', { willReadFrequently: true });
          pen.imageSmoothingQuality = 'high';
          pen.drawImage(image, 0, 0, canvas.width, canvas.height);
          var data = pen.getImageData(0, 0, canvas.width, canvas.height).data;
          end({ width: canvas.width, height: canvas.height, rgba: new Uint8Array(data.buffer) });
        } catch (e) {
          end(null);
        }
      };
      image.src = url;
    };
    document.body.appendChild(input); // or iPhones forget it before it is used
    input.click();
  });
};
