# Mental Zen — Solo Undergraduate Presentation Outline

**Target recording length: approximately 23 minutes.** Adjust this outline to the actual final build and recording. Do not claim behavior that is not demonstrated live or supported by repeatable evidence.

## Required project questions

- **MEN-U1 — Core/Must-Solve workflow:** Using synthetic data, trace private journal/mood creation and retrieval. Demonstrate that another account cannot view the first account's entries, plus empty data, deletion, conflict recovery, and reminder caps.
- **MEN-U2 — Featured AI Logic:** Generate a reflective prompt from permitted mood patterns; compare it with fixed wording; report usefulness evidence, privacy redaction, abstention, and the non-diagnostic disclosure. Be clear that current numeric evaluation is synthetic-label agreement, not a user study.

Every required question must be answered by the presenter in their own words and supported by working behavior, code/architecture, and a reproducible test/evaluation result.

## Timed sequence

| Time | Section | Evidence |
|---|---|---|
| 0:00–1:30 | Opening | Project name, individual project status (instructor-approved solo work), intended users, problem, scope, and ownership. Display MEN-U1 and MEN-U2 IDs. |
| 1:30–5:00 | Requirements and design | Navigation flow, screen overview, Firebase architecture, Firestore user-scoped data model, and privacy/security rules. |
| 5:00–13:00 | Working application — MEN-U1 | Register/sign in; create a mood check-in and journal entry; retrieve and edit it; show empty state and deletion; demonstrate a second account is denied access; show quiet hours and maximum three daily reminders. Show the relevant Firestore data and rules without exposing real user information. |
| 13:00–17:00 | Featured AI Logic — MEN-U2 | Explain numeric inputs, pattern categories, output prompt, fixed-wording baseline, synthetic evaluation set, 7/7 scenario agreement, 0/7 baseline pattern-specific matches, 1/1 sparse-data abstention, privacy boundary, failure case, fallback, and non-diagnostic disclosure. |
| 17:00–21:00 | Code and testing — lifecycle question UG-05 | Trace one owned behavior through widget, service/repository, Firebase, and UI. Show automated tests and the five Functions emulator checks. Demonstrate a boundary/failure case and state what remains emulator-only. |
| 21:00–23:00 | Individual ownership and reflection | Explain personally implemented and verified work, attributable commits, one remaining limitation, lessons learned, and next concrete improvement. |

## Supporting lifecycle question

Recommended: **UG-05 — Testing and debugging.** Explain a normal and edge case tested for a core feature, show expected versus actual behavior, and demonstrate how a test caught or prevented a regression. The reflective prompt synthetic-scenario correction is a concrete example, as are journal deletion and reminder quiet-hour tests.

Alternative: **UG-08 — Code clarity.** Walk through the `JournalRepository` data flow or the `ReflectivePromptEngine` and explain file responsibilities, validation, and tests.

## Evidence to show

- Authenticated user state and two separate synthetic test accounts.
- Firestore path `users/{uid}/entries/{entryId}` and the deployed/tested rules.
- Entry creation, edit, retrieval, deletion, and empty state.
- Reminder schedule with quiet hours and no more than three reminders per day.
- FCM topic `mental_zen_general_updates` and notification tap routing to Journal.
- Analytics DebugView events (generic events only; do not expose journal content or mood scores).
- Crashlytics test issue and Remote Config live toggle.
- Storage emulator upload, preview/retrieval, replacement, and deletion. Label this as emulator-verified, not production deployed.
- Cloud Functions emulator checks and compilation/lint results. Label them as emulator-verified, not production deployed.
- AI evaluation disclosure and fixed baseline comparison.
- APK installation and the exact Android/Flutter environment tested.

## Recording checklist

- [ ] Video is 20–25 minutes.
- [ ] Both mandatory IDs MEN-U1 and MEN-U2 are visible and answered.
- [ ] At least one personally owned lifecycle question is answered.
- [ ] All demo accounts/data are synthetic or explicitly permitted.
- [ ] No passwords, tokens, service-account credentials, real private journal content, or private records appear.
- [ ] All Firebase service claims distinguish live verification from emulator-only verification.
- [ ] Code, slides, audio, and app screens are readable and audible.
- [ ] Video access works for the grader without a permission request.
