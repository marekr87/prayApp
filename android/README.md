# Pray – Android

Native Android version (Kotlin + Jetpack Compose). Open this `android/` folder in Android Studio.

## Shared with the iOS app
- `pray/Resources/*.json` (prayers and additions) are used directly as assets – see `sourceSets` in `app/build.gradle.kts`.
- `app/src/main/assets/extras.json` is exported from `pray/L10n.swift`. After changing texts there, run:

      python3 android/tools/export_extras.py
