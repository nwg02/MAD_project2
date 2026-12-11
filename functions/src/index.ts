import {createHash} from "node:crypto";

import {initializeApp} from "firebase-admin/app";
import {
  DocumentData,
  FieldValue,
  Timestamp,
  getFirestore,
} from "firebase-admin/firestore";
import {logger, setGlobalOptions} from "firebase-functions";
import {onDocumentWritten} from "firebase-functions/v2/firestore";

initializeApp();

const db = getFirestore();

setGlobalOptions({maxInstances: 5});

/** Returns a stable hash for a processed Firestore event receipt.
 * @param {string} functionName - Name of the Cloud Function.
 * @param {string} eventId - Unique ID of the Firestore event.
 * @return {string} Stable SHA-256 document ID.
 */
function receiptDocumentId(functionName: string, eventId: string): string {
  return createHash("sha256")
    .update(`${functionName}:${eventId}`)
    .digest("hex");
}

/** Builds the private receipt document reference for a user and event.
 * @param {string} userId - Firebase Authentication user ID.
 * @param {string} functionName - Name of the Cloud Function.
 * @param {string} eventId - Unique ID of the Firestore event.
 * @return {*} Firestore document reference for the event receipt.
 */
function receiptReference(
  userId: string,
  functionName: string,
  eventId: string,
) {
  return db.doc(
    `users/${userId}/_functionEventReceipts/` +
    receiptDocumentId(functionName, eventId),
  );
}

/** Converts a finite numeric value, defaulting invalid values to zero.
 * @param {*} value - Value to validate.
 * @return {number} Finite value or zero.
 */
function finiteNumber(value: unknown): number {
  return typeof value === "number" && Number.isFinite(value) ? value : 0;
}

/** Returns whether a value is a non-null, non-array object.
 * @param {*} value - Value to inspect.
 * @return {boolean} True when the value is a record.
 */
function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

/** Extracts a valid integer mood score from a journal entry.
 * @param {DocumentData|undefined} data - Journal entry data, if present.
 * @return {number|null} Valid mood score or null.
 */
function moodScore(data: DocumentData | undefined): number | null {
  const value = data?.moodScore;
  return typeof value === "number" &&
    Number.isInteger(value) &&
    value >= 1 &&
    value <= 5 ? value : null;
}

/** Returns one when an entry exists and zero otherwise.
 * @param {DocumentData|undefined} data - Journal entry data, if present.
 * @return {number} One for an existing entry, otherwise zero.
 */
function entryExists(data: DocumentData | undefined): number {
  return data === undefined ? 0 : 1;
}

/** Returns one for a mood check-in and zero otherwise.
 * @param {DocumentData|undefined} data - Journal entry data, if present.
 * @return {number} One for a valid mood score, otherwise zero.
 */
function moodCheckInExists(data: DocumentData | undefined): number {
  return moodScore(data) === null ? 0 : 1;
}

/**
 * Maintains a private, server-generated journal summary.
 *
 * The event receipt and aggregate update are committed in one transaction.
 * Deltas are additive, so out-of-order deliveries converge to the correct
 * totals after all events have been processed.
 */
export const updateJournalStatistics = onDocumentWritten(
  {
    document: "users/{userId}/entries/{entryId}",
    retry: true,
  },
  async (event) => {
    if (!event.data) return;

    const {userId} = event.params;
    const before = event.data.before.exists ?
      event.data.before.data() : undefined;
    const after = event.data.after.exists ?
      event.data.after.data() : undefined;

    const statsRef = db.doc(`users/${userId}/system/journalStats`);
    const receiptRef = receiptReference(
      userId,
      "updateJournalStatistics",
      event.id,
    );

    const beforeScore = moodScore(before);
    const afterScore = moodScore(after);

    await db.runTransaction(async (transaction) => {
      const receiptSnapshot = await transaction.get(receiptRef);
      if (receiptSnapshot.exists) return;

      const statsSnapshot = await transaction.get(statsRef);
      const existing = statsSnapshot.data() ?? {};

      const entryCount =
        finiteNumber(existing.entryCount) +
        entryExists(after) -
        entryExists(before);

      const moodCheckInCount =
        finiteNumber(existing.moodCheckInCount) +
        moodCheckInExists(after) -
        moodCheckInExists(before);

      const moodScoreSum =
        finiteNumber(existing.moodScoreSum) +
        (afterScore ?? 0) -
        (beforeScore ?? 0);

      const storedCounts = isRecord(existing.moodScoreCounts) ?
        existing.moodScoreCounts : {};
      const moodScoreCounts: Record<string, number> = {};

      for (let score = 1; score <= 5; score++) {
        const key = String(score);
        const delta =
          Number(afterScore === score) - Number(beforeScore === score);
        moodScoreCounts[key] = finiteNumber(storedCounts[key]) + delta;
      }

      transaction.set(statsRef, {
        entryCount,
        moodCheckInCount,
        moodScoreSum,
        averageMoodScore: moodCheckInCount > 0 ?
          Number((moodScoreSum / moodCheckInCount).toFixed(2)) : null,
        moodScoreCounts,
        updatedAt: FieldValue.serverTimestamp(),
        processorVersion: 1,
      });

      transaction.create(receiptRef, {
        functionName: "updateJournalStatistics",
        processedAt: FieldValue.serverTimestamp(),
      });
    });

    logger.info("Journal statistics event processed.");
  },
);

/** Validates a reminder time in minutes after local midnight.
 * @param {*} value - Reminder time to validate.
 * @return {boolean} True when the value is an integer from 0 to 1439.
 */
function isMinute(value: unknown): value is number {
  return typeof value === "number" &&
    Number.isInteger(value) &&
    value >= 0 &&
    value < 1440;
}

/** Determines whether a local time falls inside a quiet-hours interval.
 * @param {number} minuteOfDay - Local time in minutes after midnight.
 * @param {number} quietStartMinute - Quiet-hours start in minutes.
 * @param {number} quietEndMinute - Quiet-hours end in minutes.
 * @return {boolean} True when the time is within quiet hours.
 */
function isWithinQuietHours(
  minuteOfDay: number,
  quietStartMinute: number,
  quietEndMinute: number,
): boolean {
  if (quietStartMinute === quietEndMinute) return true;
  if (quietStartMinute < quietEndMinute) {
    return minuteOfDay >= quietStartMinute &&
      minuteOfDay < quietEndMinute;
  }
  return minuteOfDay >= quietStartMinute ||
    minuteOfDay < quietEndMinute;
}

interface ReminderProjection {
  status: "deleted" | "invalid" | "disabled" | "active" | "all_suppressed";
  settingsPresent: boolean;
  userEnabled: boolean;
  effectiveEnabled: boolean;
  configuredReminderTimes: number[];
  eligibleReminderTimes: number[];
  suppressedReminderCount: number;
  quietHoursEnabled: boolean;
  quietStartMinute: number;
  quietEndMinute: number;
  topicUpdatesEnabled: boolean;
  sourceUpdatedAt: Timestamp | null;
}

/** Validates and projects reminder preferences into server-managed state.
 * @param {DocumentData|undefined} settings - User reminder settings,
 *     if present.
 * @return {ReminderProjection} Validated server-side reminder projection.
 */
function projectReminderSettings(
  settings: DocumentData | undefined,
): ReminderProjection {
  if (!settings) {
    return {
      status: "deleted",
      settingsPresent: false,
      userEnabled: false,
      effectiveEnabled: false,
      configuredReminderTimes: [],
      eligibleReminderTimes: [],
      suppressedReminderCount: 0,
      quietHoursEnabled: true,
      quietStartMinute: 1320,
      quietEndMinute: 480,
      topicUpdatesEnabled: false,
      sourceUpdatedAt: null,
    };
  }

  const rawTimes = settings.reminderTimes;
  const timesAreValid = Array.isArray(rawTimes) &&
    rawTimes.length >= 1 &&
    rawTimes.length <= 3 &&
    rawTimes.every(isMinute);

  const valid = typeof settings.enabled === "boolean" &&
    timesAreValid &&
    typeof settings.quietHoursEnabled === "boolean" &&
    isMinute(settings.quietStartMinute) &&
    isMinute(settings.quietEndMinute) &&
    typeof settings.topicUpdatesEnabled === "boolean";

  const sourceUpdatedAt =
    settings.updatedAt instanceof Timestamp ? settings.updatedAt : null;

  if (!valid || !timesAreValid) {
    return {
      status: "invalid",
      settingsPresent: true,
      userEnabled: false,
      effectiveEnabled: false,
      configuredReminderTimes: [],
      eligibleReminderTimes: [],
      suppressedReminderCount: 0,
      quietHoursEnabled: true,
      quietStartMinute: 1320,
      quietEndMinute: 480,
      topicUpdatesEnabled: false,
      sourceUpdatedAt,
    };
  }

  const configuredReminderTimes = [...new Set(rawTimes as number[])].sort(
    (first, second) => first - second,
  ).slice(0, 3);

  const quietHoursEnabled = settings.quietHoursEnabled as boolean;
  const quietStartMinute = settings.quietStartMinute as number;
  const quietEndMinute = settings.quietEndMinute as number;
  const userEnabled = settings.enabled as boolean;

  const eligibleReminderTimes = !userEnabled ? [] :
    quietHoursEnabled ?
      configuredReminderTimes.filter((minute) => !isWithinQuietHours(
        minute,
        quietStartMinute,
        quietEndMinute,
      )) : configuredReminderTimes;

  const suppressedReminderCount = userEnabled ?
    configuredReminderTimes.length - eligibleReminderTimes.length : 0;

  let status: ReminderProjection["status"];
  if (!userEnabled) {
    status = "disabled";
  } else if (eligibleReminderTimes.length === 0) {
    status = "all_suppressed";
  } else {
    status = "active";
  }

  return {
    status,
    settingsPresent: true,
    userEnabled,
    effectiveEnabled: userEnabled && eligibleReminderTimes.length > 0,
    configuredReminderTimes,
    eligibleReminderTimes,
    suppressedReminderCount,
    quietHoursEnabled,
    quietStartMinute,
    quietEndMinute,
    topicUpdatesEnabled: settings.topicUpdatesEnabled as boolean,
    sourceUpdatedAt,
  };
}

/**
 * Mirrors the user's latest reminder preferences into a server-only
 * projection. The current app remains responsible for local alarm scheduling
 * and FCM topic subscribe/unsubscribe actions on the device.
 */
export const processReminderChanges = onDocumentWritten(
  {
    document: "users/{userId}/settings/reminderPreferences",
    retry: true,
  },
  async (event) => {
    if (!event.data) return;

    const {userId} = event.params;
    const settingsRef =
      db.doc(`users/${userId}/settings/reminderPreferences`);
    const stateRef = db.doc(`users/${userId}/system/reminderState`);
    const receiptRef = receiptReference(
      userId,
      "processReminderChanges",
      event.id,
    );

    await db.runTransaction(async (transaction) => {
      const receiptSnapshot = await transaction.get(receiptRef);
      if (receiptSnapshot.exists) return;

      // Read the current document rather than trusting the event snapshot.
      // This prevents a delayed older event from overwriting newer settings.
      const settingsSnapshot = await transaction.get(settingsRef);
      const projection = projectReminderSettings(
        settingsSnapshot.exists ? settingsSnapshot.data() : undefined,
      );

      transaction.set(stateRef, {
        ...projection,
        processedAt: FieldValue.serverTimestamp(),
        processorVersion: 1,
      });

      transaction.create(receiptRef, {
        functionName: "processReminderChanges",
        processedAt: FieldValue.serverTimestamp(),
      });
    });

    logger.info("Reminder preferences event processed.");
  },
);
