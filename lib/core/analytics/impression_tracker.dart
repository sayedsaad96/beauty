import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Allowed first-party client impression events (M8-07 / NFR-16).
///
/// Only opaque entity identifiers are emitted — never names, phones,
/// addresses, free-text queries, or images.
enum ImpressionEventName {
  brandProfileViewed('brand_profile_viewed'),
  lookViewed('look_viewed');

  const ImpressionEventName(this.wireName);

  final String wireName;
}

class ImpressionRecord {
  const ImpressionRecord({
    required this.eventName,
    required this.targetId,
    required this.occurredAtUtc,
  });

  final ImpressionEventName eventName;
  final String targetId;
  final DateTime occurredAtUtc;

  /// Minimal PII-free payload suitable for first-party retention ingestion.
  Map<String, String> toJson() => {
    'event_name': eventName.wireName,
    'target_id': targetId,
    'occurred_at': occurredAtUtc.toUtc().toIso8601String(),
  };
}

typedef ImpressionSink = Future<void> Function(ImpressionRecord record);

/// Session-scoped, consent-gated impression tracker (fail-closed by default).
class ImpressionTracker {
  ImpressionTracker({
    this.analyticsConsentGranted = false,
    this.sink,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final bool analyticsConsentGranted;
  final ImpressionSink? sink;
  final DateTime Function() _clock;
  final Set<String> _seen = <String>{};

  bool record(ImpressionEventName eventName, String targetId) {
    if (!analyticsConsentGranted) return false;
    final trimmed = targetId.trim();
    if (trimmed.isEmpty) return false;
    final dedupeKey = '${eventName.wireName}:$trimmed';
    if (!_seen.add(dedupeKey)) return false;

    final activeSink = sink;
    if (activeSink != null) {
      final event = ImpressionRecord(
        eventName: eventName,
        targetId: trimmed,
        occurredAtUtc: _clock().toUtc(),
      );
      unawaited(activeSink(event).catchError((Object _) {}));
    }
    return true;
  }
}

/// Defaults to `false` (fail-closed per NFR-16) until the user opts in via
/// privacy preferences (`ANALYTICS` consent).
class AnalyticsConsentController extends Notifier<bool> {
  @override
  bool build() => false;

  void setGranted(bool granted) => state = granted;
}

final analyticsConsentProvider =
    NotifierProvider<AnalyticsConsentController, bool>(
      AnalyticsConsentController.new,
    );

final impressionSinkProvider = Provider<ImpressionSink?>((ref) => null);

final impressionTrackerProvider = Provider<ImpressionTracker>((ref) {
  final consent = ref.watch(analyticsConsentProvider);
  final sink = ref.watch(impressionSinkProvider);
  return ImpressionTracker(analyticsConsentGranted: consent, sink: sink);
});
