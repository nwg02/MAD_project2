# Mental Zen: Analytics, Crashlytics, and Remote Config

This update adds:
- Firebase Analytics screen views and generic journal/mood interaction events.
- Flutter framework and asynchronous fatal-error reporting to Crashlytics.
- A debug-only button to intentionally trigger a Crashlytics test crash.
- Remote Config defaults and two app parameters:
  - `reflective_prompts_enabled` (Boolean, default `true`)
  - `home_greeting` (String, default `Take a moment.`)

## Privacy boundary

Analytics events do not include journal text, mood scores, emotion labels, user email, or account UID. Remote Config values are client-visible; do not put secrets or private user data in Remote Config.

## 1. Install packages

From the Flutter project root:

```bash
flutter pub add firebase_analytics firebase_crashlytics firebase_remote_config
```

## 2. Re-run FlutterFire configuration

```bash
flutterfire configure
```

Choose the existing Firebase project `project2-mad-e00b5` and Android platform. Confirm that FlutterFire updates the Android Crashlytics Gradle plugin. Keep the generated `lib/firebase_options.dart`.

## 3. Copy the files

Copy:
- `lib/main.dart` over the existing `lib/main.dart`.
- `lib/services/firebase_observability_service.dart` into the same path in your project.

No other existing source files should be removed.

## 4. Configure Remote Config in Firebase Console

Open Firebase Console > project `project2-mad-e00b5` > Remote Config.

Create these parameters:

| Parameter | Type | Default |
|---|---|---|
| `reflective_prompts_enabled` | Boolean | `true` |
| `home_greeting` | String | `Take a moment.` |

Publish the configuration.

To verify the remote flag:
1. Set `reflective_prompts_enabled` to `false` and publish.
2. Relaunch the debug app after the one-minute debug fetch interval (or clear app data to force a fresh install state).
3. Open Insights. It should display the fixed-wording fallback.
4. Set the flag to `true`, publish, and relaunch to restore personalized reflective prompts.

To verify the greeting, change `home_greeting`, publish, and relaunch the app.

## 5. Run checks

```bash
dart format lib
flutter pub get
flutter analyze
flutter test
flutter run
```

## 6. Verify Analytics

In Firebase Console > Analytics > DebugView, navigate between Home, Journal, Insights, Resources, and Reminders. Create/delete a synthetic journal entry and save a synthetic mood check-in. Verify:
- `screen_view`
- `content_saved`
- `content_deleted`
- `checkin_completed`

Only generic interaction event names are sent. No journal text, mood scores, emotion labels, email addresses, or account IDs are logged.

## 7. Verify Crashlytics

In a debug build:
1. Open Resources.
2. Scroll to Developer verification.
3. Tap Send Crashlytics test crash. This intentionally closes the app.
4. Relaunch the app.
5. Check Firebase Console > Crashlytics for the test crash.

The test-crash control is only included in debug builds (`kDebugMode`), so it is absent from release builds.

## Notes

- Crashlytics initialization captures Flutter framework errors and uncaught asynchronous fatal errors.
- Remote Config uses a one-minute minimum fetch interval in debug builds and one hour in release builds.
- If the network/backend is unavailable, the app continues with its in-app Remote Config defaults.
- Google Analytics should be enabled in the Firebase project. Firebase notes that Analytics is required for Remote Config audience targeting and recommended for Crashlytics breadcrumb logs.
