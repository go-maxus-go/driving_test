import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

typedef BrowserFullscreenExitCallback = void Function();

/// Enters true browser fullscreen via the Fullscreen API (`requestFullscreen`)
/// so mobile/desktop browser chrome (address bar, tabs, status bar) is hidden
/// while viewing fullscreen images or videos.
///
/// Must be called synchronously inside a user gesture (e.g. tap handler).
/// Gracefully no-ops on browsers that do not support the Fullscreen API
/// (such as iPhone Safari outside of installed PWA standalone mode).
class BrowserFullscreenSession {
  BrowserFullscreenSession._({this.onExitedByBrowser}) {
    _listener = ((web.Event _) {
      final active = web.document.fullscreenElement != null;
      if (active) {
        _didEnterFullscreen = true;
      } else if (_didEnterFullscreen && !_disposed) {
        _didEnterFullscreen = false;
        onExitedByBrowser?.call();
      }
    }).toJS;

    try {
      web.document.addEventListener('fullscreenchange', _listener);
      if (web.document.fullscreenElement != null) {
        _didEnterFullscreen = true;
      } else {
        final root = web.document.documentElement;
        if (root != null) {
          unawaited(root.requestFullscreen().toDart.catchError((_) => null));
        }
      }
    } catch (_) {
      // Ignore on browsers without Fullscreen API support.
    }
  }

  final BrowserFullscreenExitCallback? onExitedByBrowser;
  late final JSFunction _listener;
  bool _didEnterFullscreen = false;
  bool _disposed = false;

  static BrowserFullscreenSession enter({
    BrowserFullscreenExitCallback? onExitedByBrowser,
  }) => BrowserFullscreenSession._(onExitedByBrowser: onExitedByBrowser);

  void exit() {
    if (_disposed) return;
    _disposed = true;
    try {
      web.document.removeEventListener('fullscreenchange', _listener);
      if (web.document.fullscreenElement != null) {
        unawaited(web.document.exitFullscreen().toDart.catchError((_) => null));
      }
    } catch (_) {
      // Ignore if fullscreen was already exited or unsupported.
    }
  }
}
