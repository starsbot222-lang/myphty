# Morphy

Animated greeting-card studio built with Flutter Web: particles that morph into names, roses and hearts, a free canvas with layers, a keyframe timeline, 3D objects, animated backgrounds and interactive effects (tap, swipe-to-reveal, envelope, blow out candles). Also works as a Telegram Mini App.

## Run locally

```
flutter pub get
flutter run -d chrome
```

## Deploy

The ready-built site is in `public/`. On Render: **New → Static Site**, connect this repo, leave the build command empty, set **Publish directory** to `public` (or use `render.yaml` via Blueprint).

After changing code, rebuild and refresh `public/`:

```
flutter build web --release
rm -rf public && cp -r build/web public
```
