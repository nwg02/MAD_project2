# Mental Zen: Private Journal Image Attachments

This update adds one optional image attachment per journal entry.

## What changed

- `lib/models/journal_entry.dart`: persists an optional `imagePath` field.
- `lib/services/journal_image_storage_service.dart`: validates and uploads images, reports progress, downloads through the authenticated SDK, and deletes replaced/removed files.
- `lib/main.dart`: adds image picking, upload progress, previews, and cleanup.
- `storage.rules`: allows only an authenticated owner to read, upload, update, or delete their own journal images. Uploads are limited to image MIME types and 5 MB.
- `firestore.rules`: permits the optional private Storage object path in journal documents.
- `firebase.json`: registers `storage.rules` with the Storage emulator.

Firestore stores only the Storage object path, not a tokenized public download URL. The app retrieves image bytes through the signed-in user's Storage SDK access.

## 1. Install packages

From the Flutter project root:

```bash
flutter pub add firebase_storage image_picker
```

## 2. Add the files

Extract the ZIP at the Flutter project root. It updates `lib/main.dart`, `lib/models/journal_entry.dart`, `firestore.rules`, and `firebase.json`; it adds the Storage service, Storage rules, and unit tests. It does not replace `firebase_options.dart`, authentication, notification, or observability services.

## 3. Test locally without enabling billing

Start all four local emulators from the project root:

```bash
firebase emulators:start --only auth,firestore,storage,functions
```

In a second terminal, run the app on the Android emulator with the local Firebase emulator flag:

```bash
flutter run --dart-define=MENTAL_ZEN_USE_FIREBASE_EMULATORS=true
```

The app connects Auth to `10.0.2.2:9099`, Firestore to `10.0.2.2:8080`, and Storage to `10.0.2.2:9199` for an Android emulator. This keeps test accounts, journal documents, and photos local. Use email/password test accounts in emulator mode; Google OAuth sign-in is tested separately against the live project.

For a physical Android device, use the Mac's LAN IP instead:

```bash
flutter run --dart-define=MENTAL_ZEN_USE_FIREBASE_EMULATORS=true --dart-define=MENTAL_ZEN_EMULATOR_HOST=192.168.1.10
```

Replace `192.168.1.10` with the Mac's actual LAN IP. Keep the emulator process running while using the app.

## 4. Publish/verify Firestore rules

The supplied `firestore.rules` preserves the existing user, journal, and reminder rules and allows the optional `imagePath` field. Publish these rules only after reviewing them in Firebase Console or with `firebase deploy --only firestore:rules` when ready. The emulator loads the file automatically.

## 5. Test the Storage rules locally

The emulator loads `storage.rules` through `firebase.json`. Verify in the app:

1. Sign in as a test account.
2. Create a synthetic journal entry and attach a JPG/PNG/HEIC photo smaller than 5 MB.
3. Observe the upload progress bar and save.
4. Reopen the entry and verify the photo preview loads.
5. Replace the photo and verify the new photo appears.
6. Remove the photo and save; verify the attachment disappears.
7. Try an unsupported file type or a file larger than 5 MB; the app should reject it before upload.
8. Sign in with another test account and verify it cannot retrieve the first account's image path.

## 6. Run checks

```bash
dart format lib test
flutter pub get
flutter analyze
flutter test
flutter run --dart-define=MENTAL_ZEN_USE_FIREBASE_EMULATORS=true
```

## 7. Live Cloud Storage

Live Cloud Storage is separate from the emulator and may require the Firebase Blaze plan for a new bucket. Do not upgrade the Firebase project or enable paid billing without first checking with the course instructor. Once approved, create/verify the bucket in Firebase Console, confirm the exact bucket name in `lib/firebase_options.dart`, and test the live rules before using real accounts or data.

## Privacy notes and limitations

- Photos are optional and limited to 5 MB.
- Only a Storage object path is stored in Firestore; the app does not persist a tokenized download URL.
- Storage rules require the authenticated UID to match the UID in the object path.
- The app stores one photo per journal entry; selecting another photo replaces the previous attachment after the journal document save succeeds.
- If an image upload succeeds but the Firestore write fails, the app attempts to delete the unreferenced uploaded object.
- Image uploads and previews must be demonstrated with synthetic content for the course presentation.
