import 'package:flutter_test/flutter_test.dart';
import 'package:project2/models/journal_entry.dart';

void main() {
  test('the mood scale contains five ordered choices', () {
    expect(Mood.values, hasLength(5));
    expect(Mood.values.map((mood) => mood.score).toList(), [1, 2, 3, 4, 5]);
  });

  test('a mood score resolves to its matching label', () {
    expect(Mood.fromScore(5).label, 'Good');
    expect(Mood.fromScore(1).label, 'Tough');
  });
}
