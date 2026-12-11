# Mental Zen Featured AI Logic: Reflective Prompt Engine

## Feature contract

- **Input:** At most the seven most recent valid numeric mood ratings (integers 1–5).
- **Excluded inputs:** Journal text, emotion tags, names, email addresses, account identifiers, and other free text are not passed to the engine.
- **Output:** One short, non-diagnostic reflective question, a pattern label, and a human-readable reason for selecting that question.
- **Baseline:** One fixed question, `What has been taking up the most space in your mind lately?`, used for every scenario and whenever the engine abstains.
- **Abstention:** Fewer than three valid mood ratings causes the engine to return the fixed baseline instead of describing a pattern.
- **Safety boundary:** The output is not a diagnosis, clinical assessment, treatment recommendation, or crisis service. The app must continue to display its non-clinical disclosure and crisis-resource information.

## Rule behavior

The engine applies these rules in order:

1. Fewer than three valid scores: abstain and use fixed wording.
2. A score range of at least three points: ask about variation without asserting a cause.
3. Average score of at least 4: ask what routines, people, or moments the user may want to make room for.
4. Average score of at most 2: ask whether one small source of support is available.
5. Otherwise: ask an open-ended question about what the user wants to notice.

No free-text sentiment analysis is performed. This is a transparent, rules-based implementation of the undergraduate Featured AI Logic requirement, not the graduate NLP extension.

## Fixed synthetic evaluation

The test set contains eight reproducible synthetic cases: two higher-rating patterns, two lower-rating patterns, two wide-variation patterns, one middle-range pattern, and one sparse-data case.

| Metric | Observed result | Interpretation |
|---|---:|---|
| Scenario pattern-match coverage | 7/7 eligible cases (100%) | Rule output matched the hand-authored expected pattern labels. |
| Sparse-data abstention | 1/1 cases (100%) | The engine used fixed wording when only two mood ratings were available. |
| Fixed-wording baseline pattern-specific matches | 0/7 | A single fixed sentence has no pattern-specific category; it remains a safe generic comparison. |

**Metric limitation:** These are deterministic software checks against hand-authored labels. They measure rule consistency and whether the output changes with the intended pattern. They do not measure user-perceived usefulness, mental-health outcomes, diagnostic accuracy, or clinical benefit. No participant study was performed. A presentation must describe this distinction accurately.

## Privacy and fallback

The engine receives only a list of mood scores. Firestore journal documents remain in the authenticated user's `users/{uid}/entries` path. The engine does not transmit mood scores or journal text to an external model or API. If there is insufficient valid mood history, it abstains from pattern-specific wording and returns the fixed baseline. For crisis support, the app directs users to its static resources and 988/911 guidance rather than attempting automated crisis diagnosis.

## Reproduce the evaluation

From the Flutter project root:

```bash
flutter test test/reflective_prompt_engine_test.dart
flutter analyze
flutter test
```
