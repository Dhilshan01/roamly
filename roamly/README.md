# Roamly (Flutter app)

An offline-first trip planner and travel journal. The full README is written in the docs phase.

## Release build

```bash
flutter build apk --release --dart-define=API_BASE_URL=https://YOUR-API-HOST/api
```

- The APK is written to `build/app/outputs/flutter-apk/app-release.apk`.
- `API_BASE_URL` is read at build time (`lib/core/config/app_config.dart`). Without it the app uses
  `http://10.0.2.2:4000/api`, which is the computer running the backend, as seen from the Android emulator.
- **Signing**: the release APK is signed with the **debug keys** (`android/app/build.gradle.kts`). That is
  fine for coursework and for installing on any phone or emulator, but not for the Play Store, which would
  need a private upload key.
- **HTTPS**: release builds only allow plain `http://` to `10.0.2.2`, `localhost` and `127.0.0.1`
  (`android/app/src/main/res/xml/network_security_config.xml`). A deployed API must use `https://`.
