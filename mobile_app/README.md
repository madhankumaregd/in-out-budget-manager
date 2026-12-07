# IN & OUT Budget Manager (Flutter — Android & iOS)

Cross-platform Flutter client for the **IN & OUT** personal finance platform (`Firebase Auth`, `Cloud Firestore`, `Provider`, `fl_chart`, `local_auth`, `flutter_local_notifications`).

For full system architecture, security rules, Web setup, API documentation, and size optimizations, see the root [README.md](../README.md).

## Quick Commands

```bash
flutter pub get
flutter analyze
flutter test

# Compact obfuscated ARM64 Android APK
flutter build apk --release --split-per-abi --target-platform android-arm64 --obfuscate --split-debug-info=build/app/outputs/symbols

# iOS (macOS + Xcode required; add GoogleService-Info.plist first)
cd ios && pod install && cd ..
flutter build ios --release
```
