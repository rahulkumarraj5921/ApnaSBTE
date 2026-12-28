# Apna SBTE (Phase 1)

Offline-first Android educational companion for Diploma / Polytechnic students of the State Board of Technical Education (SBTE), Bihar (Semesters 1 to 6).

> **Disclaimer:** Apna SBTE is an independent, unofficial app and is not affiliated with SBTE Bihar (https://sbte.bihar.gov.in/).

## Tech Stack

- **Framework:** Flutter (Material 3)
- **State Management:** `flutter_riverpod` (v3.x, `Notifier` / `NotifierProvider`)
- **Local Storage:** `shared_preferences` (100% offline, no login required)
- **Typography:** `google_fonts` (`Plus Jakarta Sans`, pinned to `^8.2.1` for standard `package:flutter/material.dart` compatibility)
- **Palette:** Modern Indigo (`#3F51B5`) + Teal (`#009688`) with WCAG AA high-contrast Light & Dark themes

## Folder Structure

```text
lib/
├── main.dart
├── core/
│   ├── constants/
│   │   └── app_constants.dart
│   ├── providers/
│   │   └── app_preferences_provider.dart
│   ├── theme/
│   │   └── app_theme.dart
│   └── widgets/
│       └── feature_placeholder_screen.dart
└── features/
    ├── home/
    │   ├── home_screen.dart
    │   └── main_shell.dart
    └── onboarding/
        └── onboarding_screen.dart
```

## Setup & Run (on a machine with Flutter SDK >= 3.38.0)

```bash
flutter create . --platforms=android --org in.apnasbte --project-name apna_sbte
flutter pub get
flutter analyze
flutter run
```

## Android `url_launcher` Setup (Phase 2)

After running `flutter create . --platforms=android`, add the HTTPS browser query intent inside `<manifest>` in `android/app/src/main/AndroidManifest.xml` so Android 11+ devices can query external browsers cleanly:

```xml
<queries>
  <intent>
    <action android:name="android.intent.action.VIEW" />
    <data android:scheme="https" />
  </intent>
</queries>
```

## Phase 2 Notes

- Set `AppConstants.syllabusRemoteBaseUrl` to host remote syllabus JSON files; empty uses bundled offline JSON (full Civil Sem 3 & CSE Sem 3 syllabi plus structured samples for all other branches/semesters).
- Set `AppConstants.aiBackendBaseUrl` (e.g., Phase 7 Gemini backend) to enable live `POST /api/ask-ai` requests; empty shows a clean structured Markdown demo response.

## Optional: 100% Offline Font Bundling

By default, `google_fonts` fetches `Plus Jakarta Sans` once on first online run and caches it on disk (falling back cleanly to the system sans-serif font when offline). For strictly zero network calls even on a fresh install:

1. Download the `Plus Jakarta Sans` TTF weights (400, 500, 600, 700, 800) into `assets/google_fonts/`.
2. Declare `assets/google_fonts/` under `flutter: assets:` in `pubspec.yaml`.
3. Add `GoogleFonts.config.allowRuntimeFetching = false;` in `main()` before `runApp(...)`.
