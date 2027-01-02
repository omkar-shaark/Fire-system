/// Outside a browser nothing is remembered and there is no fullscreen.
String? readPreference(String key) => null;

void writePreference(String key, String value) {}

const fullscreenSupported = false;

void toggleFullscreen() {}
