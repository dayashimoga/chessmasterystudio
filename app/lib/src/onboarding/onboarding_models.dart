/// Subphase 9.1.1 interactive first-run onboarding state persisted in SQLite.
library;

enum OnboardingSkillLevel {
  beginner(
    'beginner',
    'Beginner',
    'Learn rules, mates, forks & Tier 1–2 curriculum.',
  ),
  intermediate(
    'intermediate',
    'Intermediate',
    'Train opening repertoires, GM classics & FSRS drills.',
  ),
  advanced(
    'advanced',
    'Advanced',
    'Scout opponent PGN dossiers, Deep Calc & Video Studio.',
  );

  const OnboardingSkillLevel(this.wireName, this.label, this.description);

  final String wireName;
  final String label;
  final String description;

  static OnboardingSkillLevel fromWire(String? raw) {
    final String norm = (raw ?? '').trim().toLowerCase();
    for (final OnboardingSkillLevel level in values) {
      if (level.wireName == norm) return level;
    }
    return OnboardingSkillLevel.intermediate;
  }
}

class OnboardingStateDto {
  const OnboardingStateDto({
    this.completed = false,
    this.skillLevel = OnboardingSkillLevel.intermediate,
    this.updatedAtEpochMs = 0,
  });

  factory OnboardingStateDto.fromJson(Map<String, dynamic> json) {
    return OnboardingStateDto(
      completed: json['completed'] as bool? ?? false,
      skillLevel: OnboardingSkillLevel.fromWire(json['skill_level'] as String?),
      updatedAtEpochMs: (json['updated_at_epoch_ms'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'completed': completed,
        'skill_level': skillLevel.wireName,
        'updated_at_epoch_ms': updatedAtEpochMs,
      };

  final bool completed;
  final OnboardingSkillLevel skillLevel;
  final int updatedAtEpochMs;

  OnboardingStateDto copyWith({
    bool? completed,
    OnboardingSkillLevel? skillLevel,
    int? updatedAtEpochMs,
  }) {
    return OnboardingStateDto(
      completed: completed ?? this.completed,
      skillLevel: skillLevel ?? this.skillLevel,
      updatedAtEpochMs: updatedAtEpochMs ?? this.updatedAtEpochMs,
    );
  }
}
