# Mental Zen: FCM, reminders, quiet hours, and caps

This patch adds two distinct notification paths:

1. **Private local reminders**: user-selected daily check-in times, stored below the authenticated user's Firestore profile and scheduled on the device.
2. **Optional Firebase Cloud Messaging topic updates**: generic app announcements on the opt-in topic `mental_zen_general_updates`. These are separate from personal reminders and never carry a mood score or journal text.

## 1. Add dependencies

Run these from the Flutter project root (the directory containing `pubspec.yaml`):

```bash
flutter pub add firebase_messaging
flutter pub add flutter_local_notifications:^19.5.0
flutter pub add flutter_timezone timezone
```

`flutter_local_notifications` is pinned to the 19.5 series to avoid taking the 23.x Android Gradle Plugin 9.1.1 requirement into this existing project. Version 19.5 supports Flutter 3.22+, Android Gradle Plugin 8.6+, and compile SDK 35+. Keep the project's existing AGP and Java settings if they are newer.

## 2. Enable core-library desugaring

Open `android/app/build.gradle.kts`.

Inside the existing `android { compileOptions { ... } }` block, add:

```kotlin
isCoreLibraryDesugaringEnabled = true
```

Do not replace the project's existing Java `sourceCompatibility` or `targetCompatibility` values if they are already configured for a newer Java version.

Inside the existing `dependencies { ... }` block, add:

```kotlin
coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
```

If the file is Groovy `build.gradle` rather than Kotlin `build.gradle.kts`, use the Groovy syntax documented by the package instead.

## 3. Update AndroidManifest.xml

Open `android/app/src/main/AndroidManifest.xml`.

Add these permissions directly under the opening `<manifest>` tag, outside `<application>`:

```xml
<uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED" />
```

Inside the existing `<application>` element, add this metadata entry (do not remove existing metadata):

```xml
<meta-data
    android:name="com.google.firebase.messaging.default_notification_channel_id"
    android:value="mental_zen_reminders" />
```

Also add these receivers inside `<application>`:

```xml
<receiver
    android:exported="false"
    android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
<receiver
    android:exported="false"
    android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
    <intent-filter>
        <action android:name="android.intent.action.BOOT_COMPLETED" />
        <action android:name="android.intent.action.MY_PACKAGE_REPLACED" />
        <action android:name="android.intent.action.QUICKBOOT_POWERON" />
        <action android:name="com.htc.intent.action.QUICKBOOT_POWERON" />
    </intent-filter>
</receiver>
```

Do not add `SCHEDULE_EXACT_ALARM` or `USE_EXACT_ALARM`: this implementation deliberately uses inexact scheduling and does not need exact-alarm access.

## 4. Replace files and update Firestore rules

Copy the supplied `lib/` contents and `test/reminder_settings_test.dart` into the existing project. Replace `lib/main.dart`. Keep the project's generated `lib/firebase_options.dart` and all existing auth/journal files.

In Firebase Console → Firestore Database → Rules, replace the rules with the supplied updated `firestore.rules` and publish. The new rule permits only the signed-in owner to read/write `users/{uid}/settings/reminderPreferences`; all other unknown paths remain denied.

## 5. Run and verify

```bash
dart format lib test
flutter pub get
flutter analyze
flutter test
flutter run
```

Open the **Reminders** tab while signed in:

- Enable daily reminders and choose one to three times.
- Configure quiet hours. Reminder times inside the quiet window are suppressed, not shifted and not delivered late.
- Save settings; Android notification permission is requested only when reminders or topic updates are enabled.
- Use **Send a test notification now** to verify notification display.
- Enable **General app updates** only if you opt in to the generic FCM topic.

Settings are stored at `users/{uid}/settings/reminderPreferences`. They are not mixed with journal entries. The maximum number of recurring local reminders is three per local calendar day. FCM topic announcements are a separate opt-in category and are not part of this personal reminder cap.

## 6. Test FCM topic messages and deep links

A signed-in user can opt in to the topic `mental_zen_general_updates`. To test it, use Firebase Console → Messaging to create a notification campaign targeted at that exact topic. Include custom data:

- `route`: `insights` (or `home`, `journal`, `resources`, `reminders`)

Use generic announcement text only. Do not send sensitive mood or journal data through FCM. Test the push while the app is foregrounded, backgrounded, and terminated; tap the notification and verify the relevant tab opens.

## 7. Evidence and limitations

- The local daily schedule enforces a maximum of three scheduled notifications per local day.
- Quiet-hour matches are suppressed; they are not queued for later delivery.
- Local notifications use the device's IANA time zone and inexact Android alarms. Battery-saving modes and some device manufacturers may delay or suppress scheduled delivery.
- A daily local reminder can be tested without Cloud Functions or Blaze billing.
- FCM topic subscription/receipt is implemented, but sending scheduled/targeted messages from a trusted server is a separate server-side task. Do not claim Cloud Functions are complete based on client subscription alone.
- The test notification button is an explicit manual test and is not part of the recurring-reminder cap.
