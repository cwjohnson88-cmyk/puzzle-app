# Android, and how the offline promise is enforced — rules

Pull this before touching platform code, permissions, `pubspec.yaml`, or anything that reaches
the network.

## §1 offline enforcement — how each platform is held to it

- **Android:** the main manifest declares `tools:node="remove"` for `INTERNET` and
  `ACCESS_NETWORK_STATE`, so no dependency can merge network permission into a release build.
  Debug/profile keep INTERNET for hot reload only.
- **macOS:** `Release.entitlements` has no network entitlement.
- **Web:** `web/flutter_bootstrap.js` pins `canvasKitBaseUrl` and — less obviously —
  `fontFallbackBaseUrl`, because the engine otherwise downloads Noto fallback fonts from
  `fonts.gstatic.com` at runtime for any glyph the bundled font lacks. Verified behaviourally:
  a release build served locally made **9 requests, all same-origin**. Note the gstatic strings
  still appear in `main.dart.js` and `flutter.js` as dead defaults — **grepping the bundle is
  not the test, running it is.**
- `--no-web-resources-cdn` is **not optional** on web builds; without it CanvasKit is fetched
  from gstatic at runtime.
- No analytics, no crash reporting, no remote config, anywhere.

**Verified on a shipping artifact:** the release APK declares no INTERNET permission,
confirmed with `aapt2 dump permissions`. That matters because `image_picker` could have merged
one in.

A bundled font is part of this promise, not just a style choice — a font the engine has to go
and get is a network call.

## Jigsaw's picture chooser

`image_picker`'s gallery path is deliberately NOT used on Android. It fires
`ACTION_GET_CONTENT` with no chooser, so Android hands it to the default handler — on a Samsung
A42 that is the Files browser, with no way to reach a gallery at all. `MainActivity.kt` adds a
`puzzle_app/pick_image` method channel wrapping the intent in `Intent.createChooser`.

Two things had to be true, and both are easy to undo by accident:

- The chooser is based on **ACTION_PICK**, not ACTION_GET_CONTENT. Gallery apps register for
  PICK; file browsers register for GET_CONTENT. GET_CONTENT rides along in
  `EXTRA_INITIAL_INTENTS` so Files stays available as one icon among several rather than the
  only destination.
- `AndroidManifest.xml` needs `<queries>` entries for **both** actions. Since Android 11 an app
  only sees other apps it declares, and a chooser with one visible target skips the chooser and
  launches it directly. Without the queries block the chooser looked broken when the real
  problem was package visibility.

Neither action needs a storage permission — the chosen app returns a single URI with read
access granted — so the no-permissions promise is intact.

Verified end to end on the phone: chooser → Samsung Gallery → tap a photo → back in the app
with the picture imported and previewed. The EXIF/downscale/thumbnail pipeline ran against a
real photo.

## ⛔ Windows accessibility bridge

`MaterialApp.builder` wraps the whole app in `ExcludeSemantics` **on Windows only**. Removing
it makes release builds access-violate in `flutter_windows.dll` seconds after launch. It must
wrap the *builder*, not the home screen — dialogs and sheets live in the overlay above it.

## Bundled fonts

`assets/fonts/` carries **PuzzleSans**, which is Montserrat renamed. The OFL *requires* a
modified version to drop the Reserved Font Name, which is why it is not called Montserrat, and
requires the licence to travel with the font, which is why `OFL.txt` sits beside it and is
declared in `pubspec.yaml` assets. `NOTICE.md` records the provenance. Built by
`tool/fonts/build_puzzle_sans.py`.
