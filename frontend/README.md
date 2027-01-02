# SAARK Fire app

Shows a customer the live state of their fire pumps, on a phone and on a computer. It only displays status; it cannot operate anything.

One project, two interfaces:

| | Screens | Runs as |
| --- | --- | --- |
| Mobile | `lib/mobile/` | Android app. Also shown in a narrow browser window |
| Desktop | `lib/desktop/` | Web app, in any browser window at least 1,100 pixels wide |

Both use the same sign-in, data and fault logic, so they always report the same thing.

Dark by default. The user can switch to light, and the choice is remembered on that device.

## Run it without a server

Double-click `..\scripts\run-sample.cmd`, or:

```
flutter run -d chrome -t lib/dev/main_sample.dart
```

Sign in with `saark` / `saark2027`, or choose your own with `--dart-define=SAMPLE_USER=...` and `--dart-define=SAMPLE_PASSWORD=...`. This login opens sample data only. Never reuse it for a real account. Make the window narrow to see the mobile interface. Add `--dart-define=SCENE=standby`, `fault` or `offline` for the other states.

Everything in `lib/dev/` is for development only. `lib/main.dart` never imports it, so a real build contains no sample data or sample login.

## Run it against the backend

```
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:3000
```

## Check and build

```
..\scripts\check-frontend.cmd https://your-server
```

This analyzes and tests the code, then builds both versions for that address:

- Desktop: `build\web`
- Android: `build\app\outputs\flutter-apk\app-release.apk`

Release builds only accept an `https` address. The desktop version uses the address it was opened from when none is given; the Android app always needs one. The routes are in `API_FOR_BACKEND.md`.

Before publishing to Google Play, set up a release signing key. Until then the APK is signed with the debug key.

## Files

| Folder | Contents |
| --- | --- |
| `lib/core/` | Server routes and fields (`api.dart`, `models.dart`), session, theme choice, updates every 3 seconds |
| `lib/shared/` | Colors, status wording, pump tiles, sign-in form |
| `lib/mobile/`, `lib/desktop/` | The layout of each interface |
| `lib/dev/` | Sample data for development and tests. Not in a real build |
| `android_overlay/` | Icon and launch color, copied into `android/` by the script |
