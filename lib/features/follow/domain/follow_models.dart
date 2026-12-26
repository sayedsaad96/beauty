import 'dart:async';

import 'package:beauty/features/follow/data/follow_digest_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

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
  static const _uuid = Uuid();
  bool _mutatedSinceBuild = false;
  bool _disposed = false;

  @override
  Set<String> build() {
    _mutatedSinceBuild = false;
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    final repo = ref.watch(followDigestRepositoryProvider);
    if (repo != null) {
      unawaited(_hydrate(repo));
    }
    return const {};
  }

  Future<void> _hydrate(FollowDigestRepository repo) async {
    try {
      final fetched = await repo.fetchFollowedBrandIds();
      if (_disposed || _mutatedSinceBuild) return;
      state = fetched;
    } catch (_) {
      // Keep current local state when remote read fails or flag is OFF.
    }
  }

  void toggle(String brandId) {
    _mutatedSinceBuild = true;
    final previous = state;
    final next = Set<String>.from(previous);
    final shouldFollow = next.add(brandId);
    if (!shouldFollow) {
      next.remove(brandId);
    }
    state = next;

    final repo = ref.read(followDigestRepositoryProvider);
    if (repo == null) return;
    final digestOptIn = ref.read(weeklyDigestPreferencesProvider).optIn;
    unawaited(() async {
      final res = await repo.setBrandFollow(
        brandId: brandId,
        follow: shouldFollow,
        digestOptIn: digestOptIn,
        intentId: _uuid.v4(),
      );
      if (!res.isSuccess && !_disposed) {
        state = previous;
      }
    }());
  }
}

final followedBrandsProvider =
    NotifierProvider<LocalFollowController, Set<String>>(
      LocalFollowController.new,
    );

class LocalDigestController extends Notifier<WeeklyDigestPreferences> {
  static const _uuid = Uuid();
  bool _mutatedSinceBuild = false;
  bool _disposed = false;

  @override
  WeeklyDigestPreferences build() {
    _mutatedSinceBuild = false;
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    final repo = ref.watch(followDigestRepositoryProvider);
    if (repo != null) {
      unawaited(_hydrate(repo));
    }
    return const WeeklyDigestPreferences();
  }

  Future<void> _hydrate(FollowDigestRepository repo) async {
    try {
      final fetched = await repo.fetchDigestPreferences();
      if (_disposed || _mutatedSinceBuild) return;
      state = fetched;
    } catch (_) {
      // Keep default safe state when remote read fails.
    }
  }

  void setOptIn(bool value) {
    _mutatedSinceBuild = true;
    final previous = state;
    state = state.copyWith(optIn: value);

    final repo = ref.read(followDigestRepositoryProvider);
    if (repo == null) return;
    final followed = ref.read(followedBrandsProvider);
    unawaited(() async {
      final res = await repo.saveDigestOptIn(
        optIn: value,
        followedBrandIds: followed,
        intentId: _uuid.v4(),
      );
      if (!res.isSuccess && !_disposed) {
        state = previous;
      }
    }());
  }
}

final weeklyDigestPreferencesProvider =
    NotifierProvider<LocalDigestController, WeeklyDigestPreferences>(
      LocalDigestController.new,
    );
