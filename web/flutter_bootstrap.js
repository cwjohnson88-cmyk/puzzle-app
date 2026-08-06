// Custom bootstrap so the loader never reaches off-origin.
//
// Spec §1: the app makes zero network calls at runtime. Two defaults in the
// Flutter web engine break that, and neither is obvious:
//
//   1. CanvasKit is fetched from www.gstatic.com unless the build sets
//      useLocalCanvasKit. That is what `--no-web-resources-cdn` does, so the
//      web build MUST be run with that flag (see CLAUDE.md).
//   2. When the engine meets a glyph the bundled font lacks, it downloads a
//      Noto fallback from https://fonts.gstatic.com/s/ — at runtime, silently.
//      Pointing fontFallbackBaseUrl at our own origin stops that. A missing
//      glyph then renders as tofu, which is the correct trade for an app that
//      promises to work with the radio off.
//
// The web build has no permission model to enforce this for us, so it is
// enforced here by hand.
{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load({
  config: {
    canvasKitBaseUrl: "canvaskit/",
    fontFallbackBaseUrl: "assets/fonts/",
  },
});
