# Mental Zen — Architecture and Security Notes

## Architecture overview

Mental Zen is a Flutter Android client using Firebase Authentication and Cloud Firestore for identity and journal persistence. Firebase Messaging handles remote topic notifications; local notifications schedule user-configured reminders. A deterministic local reflective prompt engine analyzes only recent mood scores. Firebase Storage stores optional journal images. Analytics, Crashlytics, and Remote Config provide telemetry, crash reporting, and remotely controlled settings. TypeScript Cloud Functions maintain server-side projections from Firestore events.

## Firestore data model

The confirmed application paths are:

```text
users/{uid}
users/{uid}/entries/{entryId}
users/{uid}/settings/reminderPreferences
```

### Journal entry

Fields accepted by the current Firestore rules:

- `entryDate`: timestamp
- `createdAt`: timestamp
- `updatedAt`: timestamp
- `moodScore`: null or integer from 1 to 5
- `emotions`: list with no more than 10 elements
- `text`: string with a maximum length of 2,000 characters

The entry is scoped to the signed-in user's UID. Journal content is sensitive user-authored data and must not be included in analytics parameters, notification payloads, function logs, or crash messages.

### Reminder preferences

Path: `users/{uid}/settings/reminderPreferences`

Fields:

- `enabled`: boolean
- `reminderTimes`: one to three integer minute-of-day values (0–1439)
- `quietHoursEnabled`: boolean
- `quietStartMinute`: integer minute-of-day (0–1439)
- `quietEndMinute`: integer minute-of-day (0–1439)
- `topicUpdatesEnabled`: boolean
- `updatedAt`: timestamp

The client caps reminders at three per local calendar day. Quiet-hour reminders are suppressed rather than queued for later delivery. Equal quiet-hour boundaries are treated as quiet all day (fail-closed behavior).

## Authentication and trust boundaries

- Firebase Authentication identifies the user. The UID in the authenticated token is the authority for access to `/users/{uid}` and nested documents.
- Firestore security rules require `request.auth != null` and `request.auth.uid == userId` for user-owned paths.
- Unknown Firestore paths are denied by a final recursive deny rule.
- Profile writes validate the email against the authentication token and validate field types/lengths.
- Journal writes validate the field set, types, mood range, emotion-list size, and journal-text length.
- Reminder writes validate the field set, boolean fields, time ranges, and reminder-count limit.
- Admin SDK Cloud Functions bypass client Firestore rules. Function code must independently validate event data, scope work to the event's user path, avoid logging private content, and be safe under duplicate event delivery.

## Cloud Functions

Two Firestore-triggered functions are implemented:

1. Journal statistics projection for entry create/update/delete events.
2. Reminder preference projection for reminder settings changes/deletion.

The functions are TypeScript. Lint and TypeScript build passed. Five local emulator integration checks passed. The functions have **not** been deployed to production. Firestore events can be delivered more than once and may be observed out of order; the implementation uses event-receipt/transaction safeguards and should be re-tested if trigger logic changes.

## Cloud Storage

The application supports private journal image attachments. The local Storage emulator was used to test upload, retrieval/preview, replacement, and deletion. The production bucket has not been deployed. Before production deployment, inspect `storage.rules` and verify:

- A user can access only objects under their own UID namespace.
- Writes require authentication.
- Only allowed image MIME types are accepted.
- Maximum object size is enforced (the app's intended limit is 5 MB).
- Delete/update operations cannot cross user boundaries.
- Firestore image metadata, if used, cannot point to another user's object.

Do not report emulator behavior as production Storage deployment.

## Notifications and privacy

- Topic name: `mental_zen_general_updates`.
- Topic subscription is user-controlled through reminder preferences.
- FCM data includes a route identifier, not journal text or mood content.
- The application normalizes navigation routes against a fixed allow-list (`home`, `journal`, `insights`, `resources`, `reminders`).
- Local reminder notifications use generic wording and are controlled by the user's schedule and quiet hours.
- Notification permission is requested at runtime.

## Analytics and Crashlytics

Analytics tracks generic application interactions. Do not log journal text, mood scores, emotion labels, personally identifying information, authentication tokens, or image URLs. Crashlytics should capture technical error details only; do not attach journal contents or other sensitive data to logs, custom keys, or crash reasons.

## Reflective prompt privacy and safety

The prompt engine receives recent numeric mood scores only. It does not read journal text or emotion labels. It uses a minimum-data threshold; with fewer than three valid scores it abstains from pattern-specific prompting and displays fixed wording. All output is framed as a non-diagnostic reflection aid, not clinical advice.

The synthetic evaluation's 7/7 label agreement is not a user study and does not measure helpfulness or clinical outcomes. The baseline comparison is against fixed generic wording. This limitation must be stated in the presentation.

## Production deployment and billing

The local emulator tests do not deploy Cloud Functions or Cloud Storage to the production Firebase project. Production use may require the Blaze plan and a linked billing account. Obtain instructor approval and confirm budget/usage limits before upgrading or deploying. Do not commit service-account JSON files, private keys, signing keystores, access tokens, or secret-filled local configuration files.
