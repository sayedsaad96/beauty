import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Only public Brands may be followed by clients — Model Directory is never
/// exposed through follow lists (FR-RT09, AT-55).
enum FollowTargetType { brand }

class FollowedProfessional {
  const FollowedProfessional({
    required this.targetId,
    required this.displayName,
    this.targetType = FollowTargetType.brand,
  });

  final String targetId;
  final String displayName;
  final FollowTargetType targetType;
}

class WeeklyDigestPreferences {
  const WeeklyDigestPreferences({
    this.optIn = false,
    this.respectQuietHours = true,
    this.maxPerWeek = 1,
  });

  final bool optIn;
  final bool respectQuietHours;
  final int maxPerWeek;

  WeeklyDigestPreferences copyWith({
    bool? optIn,
    bool? respectQuietHours,
    int? maxPerWeek,
  }) => WeeklyDigestPreferences(
    optIn: optIn ?? this.optIn,
    respectQuietHours: respectQuietHours ?? this.respectQuietHours,
    maxPerWeek: maxPerWeek ?? this.maxPerWeek,
  );
}

class LocalFollowController extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void toggle(String brandId) {
    final next = Set<String>.from(state);
    if (!next.remove(brandId)) {
      next.add(brandId);
    }
    state = next;
  }
}

final followedBrandsProvider =
    NotifierProvider<LocalFollowController, Set<String>>(
      LocalFollowController.new,
    );

class LocalDigestController extends Notifier<WeeklyDigestPreferences> {
  @override
  WeeklyDigestPreferences build() => const WeeklyDigestPreferences();

  void setOptIn(bool value) => state = state.copyWith(optIn: value);
}

final weeklyDigestPreferencesProvider =
    NotifierProvider<LocalDigestController, WeeklyDigestPreferences>(
      LocalDigestController.new,
    );
