/// A deterministic, privacy-bounded prompt engine for Mental Zen.
///
/// Only integer mood ratings are accepted. Journal text, emotion labels,
/// account identifiers, and contact information are never passed to this
/// service. The implementation is intentionally non-diagnostic.
enum PromptPattern {
  insufficientData,
  positiveRatings,
  difficultRatings,
  variableRatings,
  mixedRatings,
}

class ReflectivePromptResult {
  const ReflectivePromptResult({
    required this.pattern,
    required this.prompt,
    required this.rationale,
    required this.moodSamplesUsed,
    required this.abstained,
  });

  final PromptPattern pattern;
  final String prompt;
  final String rationale;
  final int moodSamplesUsed;
  final bool abstained;
}

class ReflectivePromptScenario {
  const ReflectivePromptScenario({
    required this.name,
    required this.scores,
    required this.expectedPattern,
  });

  final String name;
  final List<int> scores;
  final PromptPattern expectedPattern;
}

class PromptEvaluationSummary {
  const PromptEvaluationSummary({
    required this.eligibleScenarios,
    required this.personalizedMatches,
    required this.baselineContextMatches,
    required this.sparseScenarios,
    required this.correctAbstentions,
  });

  final int eligibleScenarios;
  final int personalizedMatches;
  final int baselineContextMatches;
  final int sparseScenarios;
  final int correctAbstentions;

  double get personalizedCoverage =>
      eligibleScenarios == 0 ? 0 : personalizedMatches / eligibleScenarios;

  double get baselineCoverage =>
      eligibleScenarios == 0 ? 0 : baselineContextMatches / eligibleScenarios;

  double get abstentionRate =>
      sparseScenarios == 0 ? 0 : correctAbstentions / sparseScenarios;
}

class ReflectivePromptEngine {
  ReflectivePromptEngine._();

  static const int minimumMoodSamples = 3;
  static const int maximumMoodSamples = 7;

  /// Fixed-wording baseline used for comparison and for safe abstention.
  static const String fixedBaselinePrompt =
      'What has been taking up the most space in your mind lately?';

  static const String privacyBoundary =
      'Only the most recent mood ratings are evaluated. Journal text, emotion '
      'tags, names, email addresses, and account identifiers are not inputs.';

  static const List<ReflectivePromptScenario> syntheticScenarios = [
    ReflectivePromptScenario(
      name: 'Consistently higher ratings',
      scores: [5, 5, 4],
      expectedPattern: PromptPattern.positiveRatings,
    ),
    ReflectivePromptScenario(
      name: 'Mostly higher ratings',
      scores: [4, 4, 5],
      expectedPattern: PromptPattern.positiveRatings,
    ),
    ReflectivePromptScenario(
      name: 'Mostly lower ratings',
      scores: [1, 2, 2],
      expectedPattern: PromptPattern.difficultRatings,
    ),
    ReflectivePromptScenario(
      name: 'Persistently lower ratings',
      scores: [1, 1, 2],
      expectedPattern: PromptPattern.difficultRatings,
    ),
    ReflectivePromptScenario(
      name: 'Wide variation',
      scores: [5, 2, 4],
      expectedPattern: PromptPattern.variableRatings,
    ),
    ReflectivePromptScenario(
      name: 'Mixed ratings with a wide range',
      scores: [2, 5, 2],
      expectedPattern: PromptPattern.variableRatings,
    ),
    ReflectivePromptScenario(
      name: 'Middle-range ratings',
      scores: [3, 3, 3],
      expectedPattern: PromptPattern.mixedRatings,
    ),
    ReflectivePromptScenario(
      name: 'Insufficient history',
      scores: [3, 4],
      expectedPattern: PromptPattern.insufficientData,
    ),
  ];

  static ReflectivePromptResult generate(Iterable<int> moodScores) {
    // Accept only the bounded numeric input required for this feature.
    final scores = moodScores
        .where((score) => score >= 1 && score <= 5)
        .take(maximumMoodSamples)
        .toList(growable: false);

    if (scores.length < minimumMoodSamples) {
      return const ReflectivePromptResult(
        pattern: PromptPattern.insufficientData,
        prompt: fixedBaselinePrompt,
        rationale:
            'Fewer than three valid mood check-ins are available. The engine '
            'uses fixed wording rather than suggesting a pattern.',
        moodSamplesUsed: 0,
        abstained: true,
      );
    }

    final average = scores.reduce((a, b) => a + b) / scores.length;
    final range =
        scores.reduce((a, b) => a > b ? a : b) -
        scores.reduce((a, b) => a < b ? a : b);

    if (range >= 3) {
      return ReflectivePromptResult(
        pattern: PromptPattern.variableRatings,
        prompt:
            'Your recent ratings have varied. What felt different on days '
            'that were a little easier, if anything?',
        rationale: 'The selected ratings span at least three points on the five-point scale.',
        moodSamplesUsed: scores.length,
        abstained: false,
      );
    }

    if (average >= 4) {
      return ReflectivePromptResult(
        pattern: PromptPattern.positiveRatings,
        prompt:
            'Your recent ratings have leaned higher. What routines, people, '
            'or small moments would you like to make room for again?',
        rationale:
            'The average of the selected ratings is at least 4 out of 5.',
        moodSamplesUsed: scores.length,
        abstained: false,
      );
    }

    if (average <= 2) {
      return ReflectivePromptResult(
        pattern: PromptPattern.difficultRatings,
        prompt:
            'Your recent ratings have been on the lower side. Is there one '
            'small source of support you might choose to reach for today?',
        rationale: 'The average of the selected ratings is at most 2 out of 5.',
        moodSamplesUsed: scores.length,
        abstained: false,
      );
    }

    return ReflectivePromptResult(
      pattern: PromptPattern.mixedRatings,
      prompt:
          'Your recent ratings have been around the middle of the scale. '
          'What would you like to pay attention to today, without judging it?',
      rationale: 'The ratings do not meet the high, low, or wide-variation thresholds.',
      moodSamplesUsed: scores.length,
      abstained: false,
    );
  }

  /// Evaluates fixed synthetic cases against a hand-authored pattern label.
  /// The baseline always returns fixed wording, so it has no pattern-specific
  /// category match. This is a rule-consistency metric, not a human study.
  static PromptEvaluationSummary evaluateSyntheticScenarios() {
    var eligible = 0;
    var personalizedMatches = 0;
    const baselineMatches = 0;
    var sparse = 0;
    var abstentions = 0;

    for (final scenario in syntheticScenarios) {
      final result = generate(scenario.scores);
      if (scenario.expectedPattern == PromptPattern.insufficientData) {
        sparse++;
        if (result.abstained) abstentions++;
        continue;
      }

      eligible++;
      if (result.pattern == scenario.expectedPattern && !result.abstained) {
        personalizedMatches++;
      }

      // The fixed-wording baseline has no pattern-specific category, so it
      // matches zero of the expected pattern labels by definition.
    }

    return PromptEvaluationSummary(
      eligibleScenarios: eligible,
      personalizedMatches: personalizedMatches,
      baselineContextMatches: baselineMatches,
      sparseScenarios: sparse,
      correctAbstentions: abstentions,
    );
  }

  static String labelFor(PromptPattern pattern) {
    switch (pattern) {
      case PromptPattern.insufficientData:
        return 'Not enough data';
      case PromptPattern.positiveRatings:
        return 'Higher recent ratings';
      case PromptPattern.difficultRatings:
        return 'Lower recent ratings';
      case PromptPattern.variableRatings:
        return 'Variable recent ratings';
      case PromptPattern.mixedRatings:
        return 'Middle-range recent ratings';
    }
  }
}
