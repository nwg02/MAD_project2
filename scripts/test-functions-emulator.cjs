#!/usr/bin/env node

const admin = require("../functions/node_modules/firebase-admin");

const PROJECT_ID = "project2-mad-e00b5";
const FIRESTORE_HOST = "127.0.0.1:8080";
const WAIT_TIMEOUT_MS = 20000;
const POLL_INTERVAL_MS = 250;

process.env.FIRESTORE_EMULATOR_HOST =
  process.env.FIRESTORE_EMULATOR_HOST || FIRESTORE_HOST;

const app = admin.initializeApp({projectId: PROJECT_ID});
const db = admin.firestore(app);
const Timestamp = admin.firestore.Timestamp;

function assert(condition, message) {
  if (!condition) throw new Error(message);
}

async function waitFor(label, condition) {
  const deadline = Date.now() + WAIT_TIMEOUT_MS;
  while (Date.now() < deadline) {
    if (await condition()) {
      console.log(`PASS: ${label}`);
      return;
    }
    await new Promise((resolve) => setTimeout(resolve, POLL_INTERVAL_MS));
  }
  throw new Error(`Timed out waiting for: ${label}`);
}

async function main() {
  const userId = `emulator-demo-${Date.now()}`;
  const userRef = db.collection("users").doc(userId);
  const entryRef = userRef.collection("entries").doc("synthetic-entry");
  const statsRef = userRef.collection("system").doc("journalStats");
  const reminderRef = userRef
    .collection("settings")
    .doc("reminderPreferences");
  const reminderStateRef = userRef.collection("system").doc("reminderState");

  const now = Timestamp.now();
  await entryRef.set({
    entryDate: now,
    createdAt: now,
    updatedAt: now,
    moodScore: 4,
    emotions: ["Calm"],
    text: "Synthetic emulator test entry. Not real journal content.",
  });

  await waitFor("journal create aggregate", async () => {
    const data = (await statsRef.get()).data();
    return data?.entryCount === 1 &&
      data?.moodCheckInCount === 1 &&
      data?.averageMoodScore === 4;
  });

  await entryRef.update({moodScore: 2, updatedAt: Timestamp.now()});

  await waitFor("journal edit aggregate", async () => {
    const data = (await statsRef.get()).data();
    return data?.entryCount === 1 &&
      data?.moodCheckInCount === 1 &&
      data?.averageMoodScore === 2 &&
      data?.moodScoreCounts?.["4"] === 0 &&
      data?.moodScoreCounts?.["2"] === 1;
  });

  await entryRef.delete();

  await waitFor("journal delete aggregate", async () => {
    const data = (await statsRef.get()).data();
    return data?.entryCount === 0 &&
      data?.moodCheckInCount === 0 &&
      data?.averageMoodScore === null;
  });

  await reminderRef.set({
    enabled: true,
    reminderTimes: [600, 1320],
    quietHoursEnabled: true,
    quietStartMinute: 1320,
    quietEndMinute: 480,
    topicUpdatesEnabled: true,
    updatedAt: Timestamp.now(),
  });

  await waitFor("reminder projection and quiet-hour suppression", async () => {
    const data = (await reminderStateRef.get()).data();
    return data?.status === "active" &&
      data?.effectiveEnabled === true &&
      data?.eligibleReminderTimes?.length === 1 &&
      data?.eligibleReminderTimes?.[0] === 600 &&
      data?.suppressedReminderCount === 1 &&
      data?.topicUpdatesEnabled === true;
  });

  await reminderRef.delete();

  await waitFor("deleted reminder settings projection", async () => {
    const data = (await reminderStateRef.get()).data();
    return data?.status === "deleted";
  });

  console.log("\nAll Cloud Functions emulator checks passed.");
  console.log("Synthetic user ID:", userId);
}

main()
  .catch((error) => {
    console.error(error);
    process.exitCode = 1;
  })
  .finally(async () => {
    await app.delete();
  });
