# Musharaka — Flutter app

```bash
flutter pub get
flutter run -d chrome
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000   # Android emulator
flutter test
```

Structure: `lib/core` (network, storage, router, theme, shared widgets, realtime socket) and `lib/features/<feature>/{data,application,presentation}`. State management: Riverpod.

On Windows, if `flutter build web` fails with a "path not found" error under `build/web/assets`, the project path is too long; build from a shorter folder.
