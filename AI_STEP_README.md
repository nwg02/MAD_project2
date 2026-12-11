# Mental Zen — Featured AI Logic update

This patch adds the undergraduate Featured AI Logic: a deterministic reflective-prompt engine that uses only recent numeric mood ratings.

## Files in this patch

- `lib/main.dart` — updates the Insights screen to show the generated prompt, rationale, privacy boundary, comparison with fixed wording, and synthetic evaluation summary.
- `lib/services/reflective_prompt_engine.dart` — new prompt engine, fixed baseline, abstention rule, and reproducible synthetic evaluation scenarios.
- `test/reflective_prompt_engine_test.dart` — unit tests for pattern selection, invalid inputs, data limits, sparse-data abstention, and synthetic evaluation.
- `docs/AI_FEATURE_EVALUATION.md` — feature contract, baseline, evaluation metric, observed deterministic results, limitations, privacy, and fallback.

## Apply it

1. Make a backup of your current `lib/main.dart`.
2. Extract this ZIP into the Flutter project root (`project2`, the folder containing `pubspec.yaml`). Allow it to replace `lib/main.dart`.
3. Do not overwrite or remove `lib/firebase_options.dart`.
4. Run:

```bash
dart format lib/main.dart lib/services/reflective_prompt_engine.dart test/reflective_prompt_engine_test.dart
flutter analyze
flutter test
flutter run
```

## Verify in the app

1. Open Insights.
2. With fewer than three mood ratings, confirm that the app uses fixed wording and labels the result as insufficient data.
3. Add synthetic check-ins until there are at least three valid ratings.
4. Confirm that a pattern-specific prompt appears with a rationale.
5. Expand “How reflective prompts are evaluated” to show the fixed-wording baseline, privacy boundary, synthetic test result, and limitation.

The displayed `7/7` result is exact agreement with seven hand-authored synthetic pattern labels. It is not a user study and does not establish that people find the prompts helpful. The fixed baseline uses one generic sentence and therefore has zero pattern-specific label matches by definition. Do not describe these metrics as clinical accuracy or user benefit.
