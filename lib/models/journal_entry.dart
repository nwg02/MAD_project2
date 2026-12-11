import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class Mood {
  const Mood({
    required this.score,
    required this.label,
    required this.emoji,
    required this.color,
  });

  final int score;
  final String label;
  final String emoji;
  final Color color;

  static const List<Mood> values = [
    Mood(score: 1, label: 'Tough', emoji: '😣', color: Color(0xFFECE6ED)),
    Mood(score: 2, label: 'Low', emoji: '😔', color: Color(0xFFF2E7E4)),
    Mood(score: 3, label: 'Neutral', emoji: '😐', color: Color(0xFFF2EBDD)),
    Mood(score: 4, label: 'Okay', emoji: '🙂', color: Color(0xFFF0F0E4)),
    Mood(score: 5, label: 'Good', emoji: '😊', color: Color(0xFFE8F0E6)),
  ];

  static Mood fromScore(int score) =>
      values.firstWhere((mood) => mood.score == score, orElse: () => values[2]);
}

class JournalEntry {
  const JournalEntry({
    required this.id,
    required this.entryDate,
    required this.createdAt,
    required this.moodScore,
    required this.emotions,
    required this.text,
    this.imagePath,
  });

  final String id;
  final DateTime entryDate;
  final DateTime createdAt;
  final int? moodScore;
  final List<String> emotions;
  final String text;

  /// Private Cloud Storage object path; no public download URL is stored.
  final String? imagePath;

  Map<String, dynamic> toFirestore({required bool isNew}) {
    return {
      'entryDate': Timestamp.fromDate(entryDate),
      if (isNew) 'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': FieldValue.serverTimestamp(),
      'moodScore': moodScore,
      'emotions': emotions,
      'text': text,
      'imagePath': imagePath,
    };
  }

  factory JournalEntry.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    if (data == null) {
      throw StateError('Journal entry ${document.id} has no data.');
    }

    DateTime readDate(String key) {
      final value = data[key];
      if (value is Timestamp) return value.toDate();
      if (value is DateTime) return value;
      throw FormatException('Journal entry is missing a valid $key.');
    }

    final rawMood = data['moodScore'];
    final rawEmotions = data['emotions'];
    final rawText = data['text'];
    final rawImagePath = data['imagePath'];

    return JournalEntry(
      id: document.id,
      entryDate: readDate('entryDate'),
      createdAt: readDate('createdAt'),
      moodScore: rawMood is int ? rawMood : null,
      emotions: rawEmotions is List
          ? rawEmotions.whereType<String>().toList(growable: false)
          : const [],
      text: rawText is String ? rawText : '',
      imagePath: rawImagePath is String ? rawImagePath : null,
    );
  }

  JournalEntry copyWith({
    DateTime? entryDate,
    int? moodScore,
    List<String>? emotions,
    String? text,
    String? imagePath,
    bool clearImagePath = false,
  }) {
    return JournalEntry(
      id: id,
      entryDate: entryDate ?? this.entryDate,
      createdAt: createdAt,
      moodScore: moodScore ?? this.moodScore,
      emotions: emotions ?? this.emotions,
      text: text ?? this.text,
      imagePath: clearImagePath ? null : imagePath ?? this.imagePath,
    );
  }
}
