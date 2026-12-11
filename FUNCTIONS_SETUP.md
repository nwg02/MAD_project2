# Mental Zen Cloud Functions setup

This package adds two Firestore-triggered Cloud Functions to the existing app.
It does not deploy anything and does not change the Flutter client.

## Functions

### `updateJournalStatistics`

Trigger: `users/{userId}/entries/{entryId}`

Maintains a server-generated summary at `users/{userId}/system/journalStats`:

- `entryCount`
- `moodCheckInCount`
- `moodScoreSum`
- `averageMoodScore`
- `moodScoreCounts` (keys `1` through `5`)
- `updatedAt`
- `processorVersion`

The before/after deltas and an event receipt are committed in one Firestore
transaction. This prevents double counting when the same event is retried.
Deltas are additive, so out-of-order deliveries converge to the correct totals
after all events have been processed. A statistic can be temporarily out of
step while events are still being delivered.

### `processReminderChanges`

Trigger: `users/{userId}/settings/reminderPreferences`

Maintains a server-only projection at
`users/{userId}/system/reminderState`. It validates reminder times, removes
duplicate times, applies the quiet-hours rule, caps configured reminders at
three, and mirrors the topic-update preference. It reads the current settings
document inside its transaction, so an older delayed event cannot overwrite
newer preferences.

The Flutter app remains responsible for local reminder scheduling and FCM
topic subscribe/unsubscribe actions on the device. This function does not send
push notifications.

## Install

From the `project2` repository root:

```bash
unzip -o ~/Downloads/mental_zen_functions_step.zip -d .
cd functions
npm install
npm run lint
npm run build
cd ..
```

`functions/package.json` should have `"engines": {"node": "22"}`.

## Run the emulators

From the repository root:

```bash
firebase emulators:start --only firestore,functions
```

Open the Emulator UI at http://127.0.0.1:4000.

In a second terminal, from the repository root:

```bash
node scripts/test-functions-emulator.cjs
```

The script uses the Admin SDK against the local Firestore emulator and checks:

1. Creating a synthetic entry updates entry count and average mood.
2. Editing the mood updates mood totals without changing entry count.
3. Deleting the entry returns the counts to zero.
4. A 10:00 reminder is eligible while a 22:00 reminder is suppressed by
   22:00–08:00 quiet hours.
5. Deleting reminder preferences produces a `deleted` projection.

All test data uses a synthetic emulator-only user ID. No production data is
modified.

## Privacy and deployment

The `system` documents and `_functionEventReceipts` subcollection are
server-managed. Existing Firestore rules do not grant client access to these
paths. Do not add client write access to them.

The functions do not read or log journal text, emotion labels, email addresses,
or notification tokens.

Do not deploy until the project owner has checked the Firebase billing plan
and confirmed course approval. Cloud Functions deployment requires Blaze.
