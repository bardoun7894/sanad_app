import 'package:flutter/material.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';

enum MoodType { happy, calm, anxious, sad, angry, tired }

extension MoodTypeExtension on MoodType {
  /// Canonical display order shared across Home, LogMoodSheet, Journal, and Insights.
  static const List<MoodType> canonicalOrder = MoodType.values;

  static String svgAsset(MoodType mood) {
    switch (mood) {
      case MoodType.happy:
        return 'assets/icons/soft_glass/mood_happy.svg';
      case MoodType.calm:
        return 'assets/icons/soft_glass/mood_calm.svg';
      case MoodType.anxious:
        return 'assets/icons/soft_glass/mood_anxious.svg';
      case MoodType.sad:
        return 'assets/icons/soft_glass/mood_sad.svg';
      case MoodType.angry:
        return 'assets/icons/soft_glass/mood_angry.svg';
      case MoodType.tired:
        return 'assets/icons/soft_glass/mood_tired.svg';
    }
  }

  static Color backgroundColor(MoodType mood) {
    switch (mood) {
      case MoodType.happy:
        return AppColors.moodHappy;
      case MoodType.calm:
        return AppColors.moodCalm;
      case MoodType.anxious:
        return AppColors.moodAnxious;
      case MoodType.sad:
        return AppColors.moodSad;
      case MoodType.angry:
        return AppColors.moodAngry;
      case MoodType.tired:
        return AppColors.moodTired;
    }
  }

  static String localizedLabel(MoodType mood, S s) {
    switch (mood) {
      case MoodType.happy:
        return s.moodHappy;
      case MoodType.calm:
        return s.moodCalm;
      case MoodType.anxious:
        return s.moodAnxious;
      case MoodType.sad:
        return s.moodSad;
      case MoodType.angry:
        return s.moodAngry;
      case MoodType.tired:
        return s.moodTired;
    }
  }

  static String emoji(MoodType mood) {
    switch (mood) {
      case MoodType.happy:
        return '\u{1F60A}';
      case MoodType.calm:
        return '\u{1F60C}';
      case MoodType.anxious:
        return '\u{1F630}';
      case MoodType.sad:
        return '\u{1F622}';
      case MoodType.angry:
        return '\u{1F621}';
      case MoodType.tired:
        return '\u{1F634}';
    }
  }

  static String label(MoodType mood) {
    switch (mood) {
      case MoodType.happy:
        return 'سعيد';
      case MoodType.calm:
        return 'هادئ';
      case MoodType.anxious:
        return 'قلق';
      case MoodType.sad:
        return 'حزين';
      case MoodType.angry:
        return 'غاضب';
      case MoodType.tired:
        return 'متعب';
    }
  }
}
