# Mental Zen — Final Submission Checklist

Due: **December 13, 2026 at 11:59 PM** (course deadline supplied in the project requirements).

## Repository

- [ ] Create/use the single Mental Zen GitHub repository.
- [ ] Verify repository visibility and grader access according to course instructions.
- [ ] Commit Flutter source, `functions/`, Firestore/Storage rules, Firebase configuration, README, architecture/security notes, and `AI_Usage_Log.md`.
- [ ] Confirm no service-account keys, tokens, signing keystores, real user data, private journal content, or secret-filled local files are committed.
- [ ] Ensure README contains tested setup, run, test, emulator, and release-build commands.
- [ ] Add final slide deck and APK to the repository or direct accessible README links.
- [ ] Verify the repository and linked artifacts from a signed-out browser or approved grader account.

## Technical checks

- [ ] `flutter analyze` has no errors; resolve remaining informational lints if practical.
- [ ] `flutter test` passes from a clean checkout.
- [ ] `npm run lint` passes in `functions/`.
- [ ] `npm run build` passes in `functions/`.
- [ ] `node scripts/test-functions-emulator.cjs` passes with the required emulators running.
- [ ] Confirm Authentication and Firestore behavior against the intended Firebase project.
- [ ] Confirm FCM topic delivery and deep-link routing.
- [ ] Confirm Analytics events in DebugView and ensure no private journal/mood data is included.
- [ ] Confirm Crashlytics receives a test crash.
- [ ] Confirm Remote Config changes alter the app as documented.
- [ ] Confirm Storage upload, retrieval, replacement, deletion, and security behavior. Clearly document emulator-only verification if no production bucket is deployed.
- [ ] Confirm Functions triggers and idempotency using emulator evidence. Clearly document that Functions are not production deployed if no deployment occurred.
- [ ] Test account isolation, empty-state behavior, deletion, invalid inputs, quiet hours, and reminder caps.

## APK

- [ ] Run `flutter clean`, `flutter pub get`, `flutter test`, and `flutter build apk --release`.
- [ ] Install the release APK on a real Android device or emulator and test the documented flow.
- [ ] Register release signing SHA fingerprints if Google sign-in is part of the release test.
- [ ] Record Flutter/Dart versions, Android API/device, install steps, and any demo-account instructions.
- [ ] Store APK in a GitHub Release or a clearly named repository location and link it from README.

## Presentation

- [ ] Create the PowerPoint with team/project information (identify the solo arrangement approved by the professor), screen/design evidence, architecture/data model, question IDs, code excerpts, test results, and limitations.
- [ ] Answer MEN-U1 and MEN-U2 for the undergraduate track.
- [ ] Answer at least one personally owned lifecycle question.
- [ ] Demonstrate required services and distinguish emulator-only from production-live evidence.
- [ ] Record a 20–25 minute video with clear audio, readable slides/code/app, and live explanation.
- [ ] Upload as an unlisted/public YouTube video or accessible Google Drive video.
- [ ] Test video playback from a signed-out browser or grader account.

## iCollege submission

- [ ] Submit the GitHub repository URL.
- [ ] Submit the direct presentation video URL.
- [ ] Verify repository, video, PowerPoint, and APK are all accessible to the grader.
