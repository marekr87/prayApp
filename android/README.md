# Pray – Android

Native Android version (Kotlin + Jetpack Compose). Open this `android/` folder in Android Studio.

## Shared with the iOS app
- `pray/Resources/*.json` (prayers and additions) are used directly as assets – see `sourceSets` in `app/build.gradle.kts`.
- `app/src/main/assets/extras.json` is exported from `pray/L10n.swift`. After changing texts there, run:

      python3 android/tools/export_extras.py

- `app/src/main/assets/extras_android.json` replaces whole texts (all 12 languages) where Android differs from iOS, e.g. the guide on languages and appearance. Update it too when those texts change in `L10n.swift`.

## App icon
The Home Screen icon follows the theme through three activity aliases (`LauncherIcon.kt`): light, dark, and the default one. Launchers keep the icon they loaded, so with the System theme the app picks the light or dark icon itself when it goes to the background.
