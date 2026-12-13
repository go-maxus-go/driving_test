typedef BrowserFullscreenExitCallback = void Function();

/// No-op implementation on non-web platforms where native OS fullscreen/edge-to-edge
/// behavior is handled by Flutter's [SystemUiOverlayStyle].
class BrowserFullscreenSession {
  const BrowserFullscreenSession._();

  static BrowserFullscreenSession enter({
    BrowserFullscreenExitCallback? onExitedByBrowser,
  }) => const BrowserFullscreenSession._();

  void exit() {}
}
