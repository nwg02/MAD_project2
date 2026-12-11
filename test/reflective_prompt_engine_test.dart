import 'package:flutter_test/flutter_test.dart';
import 'package:project2/services/reflective_prompt_engine.dart';

void main() {
  group('ReflectivePromptEngine', () {
    test('abstains when fewer than three valid mood ratings are available', () {
      final result = ReflectivePromptEngine.generate([3, 4]);

      expect(result.abstained, isTrue);
      expect(result.pattern, PromptPattern.insufficientData);
      expect(result.prompt, ReflectivePromptEngine.fixedBaselinePrompt);
    });

    test('uses the lower-rating pattern for consistently lower scores', () {
      final result = ReflectivePromptEngine.generate([1, 2, 2]);

      expect(result.abstained, isFalse);
      expect(result.pattern, PromptPattern.difficultRatings);
      expect(result.prompt, contains('source of support'));
    });

    test('detects a wide range before applying average thresholds', () {
      final result = ReflectivePromptEngine.generate([5, 2, 4]);

      expect(result.pattern, PromptPattern.variableRatings);
      expect(result.prompt, contains('varied'));
    });

    test('ignores invalid scores and uses at most seven valid ratings', () {
      final result = ReflectivePromptEngine.generate([
        0,
        5,
        5,
        4,
        4,
        4,
        4,
        4,
        1,
        1,
      ]);

      expect(result.moodSamplesUsed, 7);
      expect(result.pattern, PromptPattern.positiveRatings);
    });

    test('synthetic evaluation matches all expected labels and abstains on sparse data', () {
      final result = ReflectivePromptEngine.evaluateSyntheticScenarios();

      expect(result.eligibleScenarios, 7);
      expect(result.personalizedMatches, 7);
      expect(result.sparseScenarios, 1);
      expect(result.correctAbstentions, 1);
      expect(result.personalizedCoverage, 1);
      expect(result.abstentionRate, 1);
    });

    test('privacy contract names only mood ratings as engine input', () {
      expect(ReflectivePromptEngine.privacyBoundary, contains('Journal text'));
      expect(ReflectivePromptEngine.privacyBoundary, contains('not inputs'));
    });
  });
}
