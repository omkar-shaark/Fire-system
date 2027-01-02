import 'package:web/web.dart' as web;

const _prefix = 'saark_fire.';

/// Display preferences only. Nothing about the session or the site is stored.
String? readPreference(String key) {
  try {
    return web.window.localStorage.getItem('$_prefix$key');
  } catch (_) {
    return null; // Storage can be blocked by the browser.
  }
}

void writePreference(String key, String value) {
  try {
    web.window.localStorage.setItem('$_prefix$key', value);
  } catch (_) {
    // The choice then lasts until the page is closed.
  }
}

bool get fullscreenSupported => web.document.fullscreenEnabled;

void toggleFullscreen() {
  if (web.document.fullscreenElement == null) {
    web.document.documentElement?.requestFullscreen();
  } else {
    web.document.exitFullscreen();
  }
}
