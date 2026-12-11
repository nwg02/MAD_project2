# Mental Zen: Firebase Authentication and private journal setup

This implementation expects the Flutter package name to be `project2`. Confirm it with:

```bash
grep '^name:' pubspec.yaml
```

If the package name differs, replace `package:project2/` in the Dart imports with the package name shown in `pubspec.yaml`.

## 1. Add Google Sign-In and refresh the Firebase configuration

Run from the Flutter project root (the directory containing `pubspec.yaml`):

```bash
flutter pub add google_sign_in
flutterfire configure
```

Choose the same Firebase project and Android app already registered for Mental Zen. Keep the generated `lib/firebase_options.dart`; it is not included in this patch because it is specific to your Firebase project.

## 2. Add the Android debug SHA-1 for Google sign-in

From the project root:

```bash
cd android
./gradlew signingReport
cd ..
```

In the output, find the `debug` variant and copy its `SHA1` fingerprint. In Firebase Console, open Project settings, select the Android app under Your apps, add the SHA certificate fingerprint, and save. Use the debug SHA-1 for local testing. Register a release SHA-1 before distributing a release-signed APK.

## 3. Publish Firestore security rules before creating an app account

The included `firestore.rules` file restricts each profile and journal subcollection to the authenticated user whose UID appears in the document path. It validates the journal fields and limits mood values, emotion count, and entry text length.

In Firebase Console:

1. Open Firestore Database.
2. Select the Rules tab.
3. Replace the editor contents with the contents of `firestore.rules`.
4. Click Publish.

Do this before creating the first Mental Zen account. Production-mode Firestore denies client access until rules are published.

The root `firebase.json` points Firebase CLI deployments to this same rules file. After selecting your project with `firebase use --add`, you can deploy with:

```bash
firebase deploy --only firestore:rules
```

## 4. Copy the implementation files

Copy the supplied files and folders into the existing Flutter project, preserving their paths. Replace `lib/main.dart` and `test/widget_test.dart`; add the new `lib/models`, `lib/screens`, `lib/services`, `firestore.rules`, and `firebase.json` files. Do not delete your generated `lib/firebase_options.dart`.

## 5. Analyze and run

```bash
dart format lib test
flutter pub get
flutter analyze
flutter test
flutter run
```

## 6. Verify the first authentication and journal flow

1. Register a test account with email and password.
2. Confirm the app opens the Home screen after registration.
3. Create a mood check-in with a short synthetic note.
4. Open Journal and confirm the entry appears.
5. Stop and relaunch the app; sign in with the same test account and confirm the entry remains.
6. Edit the entry, confirm the change appears, then delete it and confirm it disappears.
7. Sign out and confirm the authentication screen appears.
8. Test Google sign-in after the SHA-1 fingerprint has been registered.

Use synthetic data only. Do not use real personal journal content for testing or the presentation.

## Notes and current scope

- Email/password registration, sign-in, password-reset email, Google sign-in, and sign-out are implemented.
- User profiles and journal records are scoped below `users/{uid}`.
- Journal records are persisted in Cloud Firestore and observed through a realtime snapshot stream.
- This is the first Firebase-backed implementation step. Account deletion with subcollection cleanup, conflict-version handling, Storage, Messaging, Functions, Remote Config, Analytics, Crashlytics, and the complete reflective-prompt evaluation remain to be implemented and tested.
- Do not claim the app is fully compliant with the project checklist until those remaining features and the required failure/unauthorized tests are demonstrated.
