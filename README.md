# Mental Zen

**Mental Wellness Journal — Flutter and Firebase project**

Mental Zen is a private journaling and mood-tracking Android application. It lets an authenticated user record dated mood check-ins, write and manage journal entries, review simple mood patterns, receive user-controlled reminders, attach images to entries, and view bounded reflective prompts. The app is for journaling and self-reflection; it is not a diagnosis, treatment, medical provider, or crisis service.

## Project information

- Flutter/Dart application
- Android application ID: `com.example.project2`
- Dart package name: `project2`
- Firebase project ID: `project2-mad-e00b5`
- Primary Firebase Android app ID: `1:442924501384:android:dd49847cba962ca8e2923d`
- Individual project: developed by one student with instructor approval

## Features

- Firebase Authentication with email/password and Google sign-in, plus password reset and sign-out.
- Cloud Firestore journal persistence scoped to the authenticated user's UID.
- Dated mood entries with a 1–5 mood score, optional emotion tags, and journal text.
- Journal entry creation, editing, retrieval, and deletion.
- Mood summaries and reflective prompts with a sparse-data fallback.
- User-controlled daily reminders with no more than three scheduled times per day, quiet hours, and suppression of reminders during quiet hours.
- Firebase Cloud Messaging topic subscription (`mental_zen_general_updates`) with route data used for in-app navigation.
- Private image attachments with upload progress, preview, replacement, and deletion.
- Firebase Analytics events, Crashlytics error reporting, and Remote Config feature settings.
- Two Firestore-triggered Cloud Functions for journal statistics and reminder-setting projections.

## Technology and service status

The following status distinguishes a successful local test from a production deployment. Do not describe emulator-tested services as deployed to Firebase production.

| Area | Verification status |
|---|---|
| Email/password and Google authentication | Tested against the configured Firebase project |
| Firestore journal persistence | Tested against the configured Firebase project; entries persisted after sign-out/sign-in |
| Firestore ownership rules | Rules implemented; retain cross-account denial tests as release evidence |
| Reflective prompt engine | Unit tests passed with synthetic scenarios |
| Reminder preferences and quiet-hour behavior | Tested in the app and in automated tests |
| FCM topic delivery and deep link | Live topic notification sent; tap opened the Journal tab |
| Cloud Functions | TypeScript build and lint passed; five emulator integration checks passed; not deployed to production |
| Cloud Storage | Upload, preview/retrieval, replacement, and deletion tested using the local Storage emulator; production bucket not deployed |
| Analytics | Events observed in Firebase Analytics DebugView |
| Crashlytics | Test crash observed in Firebase Crashlytics |
| Remote Config | Remote parameter change observed to alter app behavior |

**Billing/deployment note:** Cloud Storage and Cloud Functions production deployment may require the Firebase Blaze plan. They were tested locally with Firebase emulators. Do not upgrade the Firebase project or deploy paid services without the instructor's approval and an explicit budget decision.

## Requirements

Install and configure:

- Flutter SDK and Dart SDK
- Android Studio/Android SDK and an Android emulator or device
- Firebase CLI
- FlutterFire CLI
- Node.js 22 for the Cloud Functions runtime

Confirm installed versions with:

```bash
flutter --version
dart --version
node --version
firebase --version
```

The `functions/package.json` runtime is configured for Node 22. The developer workstation used Node 24 during local setup, which caused an `EBADENGINE` warning during npm installation; use Node 22 for the closest match to the Functions runtime.

## Configure the Flutter app

Run commands from the repository root (the directory containing `pubspec.yaml`):

```bash
flutter pub get
flutterfire configure
```

Select Firebase project `project2-mad-e00b5` and Android app `com.example.project2`. The command generates `lib/firebase_options.dart` and updates Android Firebase configuration. Keep that generated client configuration in sync with the selected Firebase project. Never add service-account private keys, FCM server credentials, signing keys, or tokens to the Flutter app or repository.

Run the production-configured app with:

```bash
flutter run
```

For Google sign-in on Android, register the appropriate SHA certificate fingerprints in the Firebase Android app settings. A debug SHA-1 was registered during development. Register a release signing fingerprint before testing Google sign-in in a release build.

## Run locally with Firebase emulators

The project is configured with these local emulator ports:

| Emulator | Port |
|---|---:|
| Authentication | 9099 |
| Functions | 5001 |
| Firestore | 8080 |
| Storage | 9199 |
| Emulator UI | 4000 |

Start the services from the repository root:

```bash
firebase emulators:start --only auth,firestore,storage,functions
```

In another terminal, launch the Android app with the emulator switch:

```bash
flutter run --dart-define=MENTAL_ZEN_USE_FIREBASE_EMULATORS=true
```

Android emulators reach host-loopback services through `10.0.2.2`. Use a separate test account with the Authentication emulator; production accounts and data are not copied into the emulator. Emulator UI: <http://127.0.0.1:4000>.

## Run tests and static checks

Flutter checks:

```bash
dart format lib test
flutter pub get
flutter analyze
flutter test
```

The Storage update was followed by a successful run of all 19 Flutter tests. `flutter analyze` reported two informational unused-import notices in `lib/main.dart` (not build errors); clean these up if they remain in the final checkout and rerun the checks.

Cloud Functions checks:

```bash
cd functions
npm install
npm run lint
npm run build
cd ..
```

Emulator integration tests (with Firestore and Functions emulators running):

```bash
node scripts/test-functions-emulator.cjs
```

Five Functions emulator checks passed during development: journal create aggregate, journal edit aggregate, journal delete aggregate, reminder projection/quiet-hour suppression, and deleted reminder settings projection.

## Firebase configuration and security

- Firestore rules are in `firestore.rules`.
- Storage rules are in `storage.rules`.
- Firebase project/emulator configuration is in `firebase.json` and `.firebaserc`.
- Android Firebase client configuration is generated by FlutterFire.
- See [`docs/ARCHITECTURE_AND_SECURITY.md`](docs/ARCHITECTURE_AND_SECURITY.md) for data paths, trust boundaries, and security review notes.

Review the final `storage.rules` and `firebase.json` before submission. Do not claim production Storage/Functions deployment unless it has actually been deployed and verified.

## Featured AI Logic (MEN-U2)

Mental Zen uses a deterministic, rule-based reflective prompt engine rather than sending private journal content to a generative AI service. It receives permitted mood scores (integers 1–5) from recent check-ins, categorizes the pattern, and selects a reflective question. When fewer than three valid mood scores are available, it abstains from personalized pattern interpretation and uses fixed wording.

The privacy boundary excludes journal text, email addresses, user identifiers, and emotion-tag text from the prompt engine. Its outputs are reflective questions, not diagnosis or clinical recommendations.

Development evaluation used hand-authored synthetic scenarios:

- Pattern-label match: 7 of 7 eligible scenarios (100%) after correcting one inconsistent synthetic scenario.
- Fixed generic wording baseline: 0 of 7 pattern-specific matches because the same generic wording is returned for every pattern.
- Sparse-data abstention: 1 of 1 scenario correctly used the fallback.

These are agreement measurements against synthetic labels, not evidence of human usefulness, clinical efficacy, or real-world accuracy. The limitations and fallback are disclosed in the app. See [`AI_Usage_Log.md`](AI_Usage_Log.md).

## Final release build

Build a release APK from the repository root:

```bash
flutter clean
flutter pub get
flutter test
flutter build apk --release
```

Expected output location:

```text
build/app/outputs/flutter-apk/app-release.apk
```

Install and test the APK on an Android device/emulator before submitting it. If Google sign-in is included in the release demo, configure the release SHA-1 fingerprint in Firebase first. Document the tested Android device/API level and Flutter version in the final submission.

## Submission artifacts

The final repository must contain or link to:

1. The GitHub repository URL (submitted separately in iCollege).
2. The accessible 20–25 minute presentation video URL (submitted separately in iCollege).
3. The PowerPoint deck (stored here or linked directly).
4. The tested Android APK (stored in a GitHub Release or a documented repository location).

See [`docs/PRESENTATION_OUTLINE.md`](docs/PRESENTATION_OUTLINE.md) and [`docs/FINAL_SUBMISSION_CHECKLIST.md`](docs/FINAL_SUBMISSION_CHECKLIST.md). Ensure the repository, deck, APK, and video are accessible to the grader without requesting permission.
