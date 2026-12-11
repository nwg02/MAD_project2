# AI Usage Log — Mental Zen

This log records AI assistance used during development. The student remains responsible for reviewing, understanding, testing, and explaining all submitted code. Update this file if additional AI-generated changes are made.

## Tools used

- ChatGPT (OpenAI): assistance with Flutter/Dart implementation, Firebase setup instructions, TypeScript Cloud Functions, test design, debugging, and documentation.
- Firebase CLI / FlutterFire CLI: project configuration and local emulator setup (developer tools, not generative AI).

## Recorded AI-assisted work

| Area | AI assistance | Student verification / outcome |
|---|---|---|
| Flutter application foundation | Drafted the initial Mental Zen UI structure and replacement `main.dart` implementation. | Ran the app and Flutter analysis/tests; continued development from the starter project. |
| Mood and journal workflow | Assisted with mood check-ins, dated journal entries, optional emotion tags, entry create/edit/delete, and mood summaries. | Tested the application and verified Firestore persistence across sign-out/sign-in. |
| Firebase Authentication and Firestore | Provided integration guidance and code for email/password, Google sign-in, user-specific journal paths, and security rules. | Registered Android SHA-1, completed Google sign-in, created entries, and verified persistence in the Firebase project. |
| Reflective prompt engine | Helped implement a deterministic rules-based engine, minimum-data fallback, synthetic scenarios, and baseline comparison. | Ran unit tests. One synthetic scenario initially failed because its values did not meet the intended variable-pattern threshold; the test data was corrected and the full test suite passed. |
| Reminders and notifications | Assisted with local reminder scheduling, quiet hours, daily caps, FCM topic subscription, and route handling. | Tested reminder behavior; sent a topic notification to `mental_zen_general_updates` and confirmed tapping it opened the Journal tab. |
| Analytics, Crashlytics, Remote Config | Assisted with service initialization, generic analytics events, crash reporting, and Remote Config feature parameters. | Observed events in Analytics DebugView, observed the test crash in Crashlytics, and verified a Remote Config change altered app behavior. |
| Cloud Functions | Drafted TypeScript Firestore triggers for journal-statistics and reminder-setting projections and an emulator test script. | Fixed lint documentation requirements; `npm run lint` and `npm run build` passed. Five Functions emulator checks passed. Functions were not deployed to production. |
| Cloud Storage | Assisted with image attachment upload, progress, preview/retrieval, replacement, deletion, and Storage rules. | Used a synthetic image and verified upload, preview, and deletion against the local Storage emulator. Production Storage was not deployed. |
| Documentation and submission planning | Assisted with README structure, architecture/security notes, and presentation planning. | Student must review all documentation, verify repository files, and ensure the final evidence matches the submitted build. |

## Featured AI Logic contract (MEN-U2)

- **Purpose:** Offer a gentle reflective question based on a limited pattern in recent mood check-ins.
- **Inputs:** Recent numeric mood scores (1–5) selected from the user's own mood records. The engine does not receive journal text, names, email addresses, user IDs, or emotion-tag text.
- **Outputs:** A pattern label, a short reflective prompt, and a rationale; fixed wording is used when data is insufficient.
- **Non-AI baseline:** One fixed generic reflective question returned regardless of the mood pattern.
- **Evaluation set:** Hand-authored synthetic scenarios with expected pattern labels plus a sparse-data scenario.
- **Metric:** Synthetic scenario pattern-label agreement.
- **Observed result:** 7/7 eligible synthetic scenarios matched their expected labels; fixed generic wording had 0/7 pattern-specific matches; the sparse-data case correctly abstained 1/1.
- **Failure case / correction:** An initial synthetic variable-pattern case used `[2, 4, 2]`, whose range did not meet the engine's configured threshold. The scenario was corrected to `[2, 5, 2]`, and the tests then passed.
- **Privacy boundary:** Journal text and personal identifiers are not sent to an external language model. The feature runs as deterministic local rules over numeric mood scores.
- **Fallback:** Fewer than three valid mood scores produces fixed wording instead of a pattern-specific insight.
- **Limitations:** These figures demonstrate agreement with hand-authored synthetic labels only. They do not establish user-perceived usefulness, psychological validity, clinical safety across all cases, or health outcomes. The app states that it is non-diagnostic and not a substitute for professional care.

## Student review responsibilities

Before submission, the student should:

1. Read and understand every AI-assisted file included in the repository.
2. Re-run `flutter analyze`, `flutter test`, Functions lint/build, and emulator tests from the README.
3. Inspect Firestore and Storage rules and verify privacy behavior with a second test account.
4. Confirm no credentials, service-account keys, private journal data, or real user data are committed.
5. Be prepared to modify one owned behavior live during the presentation and explain what the tests prove and do not prove.
