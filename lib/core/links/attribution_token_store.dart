import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const attributionStorageKey = 'beauty_attribution_tokens_v1';

abstract interface class AttributionKeyValue {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

final class _FlutterSecureAttributionKeyValue implements AttributionKeyValue {
  const _FlutterSecureAttributionKeyValue(this._storage);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class AttributionRecord {
  const AttributionRecord({
    required this.brandId,
    required this.token,
    required this.expiresAt,
    this.sourceKind = 'DISCOVERY',
  });

  final String brandId;
  final String token;
  final DateTime expiresAt;
  final String sourceKind; // 'SHARE_LINK' | 'DISCOVERY'

  bool isExpired(DateTime now) => !expiresAt.isAfter(now);
  bool get isShareLink => sourceKind == 'SHARE_LINK';

  Map<String, dynamic> toJson() => {
    'brand_id': brandId,
    'token': token,
    'expires_at': expiresAt.toUtc().toIso8601String(),
    'source_kind': sourceKind,
  };

  factory AttributionRecord.fromJson(Map<String, dynamic> json) =>
      AttributionRecord(
        brandId: json['brand_id'] as String,
        token: json['token'] as String,
        expiresAt: DateTime.parse(json['expires_at'] as String).toUtc(),
        sourceKind: json['source_kind'] as String? ?? 'DISCOVERY',
      );
}

/// Persists server-issued HMAC attribution tokens per brand in encrypted
/// secure storage so tokens survive navigation, cold starts, and guest OTP.
final class AttributionTokenStore {
  AttributionTokenStore({AttributionKeyValue? storage})
    : _storage =
          storage ??
          const _FlutterSecureAttributionKeyValue(FlutterSecureStorage());

  final AttributionKeyValue _storage;
  final Map<String, AttributionRecord> _cache = {};
  bool _hydrated = false;

  Future<void> _hydrateIfNeeded({DateTime? now}) async {
    if (_hydrated) return;
    _hydrated = true;
    try {
      final raw = await _storage.read(attributionStorageKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final current = (now ?? DateTime.now()).toUtc();
      var removedExpired = false;
      for (final entry in decoded.entries) {
        final record = AttributionRecord.fromJson(
          entry.value as Map<String, dynamic>,
        );
        if (record.isExpired(current)) {
          removedExpired = true;
        } else {
          _cache[entry.key] = record;
        }
      }
      if (removedExpired) {
        await _persist();
      }
    } catch (_) {
      // Best-effort hydration; never break navigation or booking.
    }
  }

  Future<void> _persist() async {
    try {
      if (_cache.isEmpty) {
        await _storage.delete(attributionStorageKey);
        return;
      }
      final map = <String, dynamic>{
        for (final entry in _cache.entries) entry.key: entry.value.toJson(),
      };
      await _storage.write(attributionStorageKey, jsonEncode(map));
    } catch (_) {
      // Best-effort persistence when platform keystore is unavailable.
    }
  }

  Future<void> save({
    required String brandId,
    required String token,
    String sourceKind = 'DISCOVERY',
    Duration ttl = const Duration(days: 7),
    DateTime? now,
  }) async {
    final trimmed = token.trim();
    if (brandId.isEmpty || trimmed.isEmpty) return;
    final current = (now ?? DateTime.now()).toUtc();
    // Always hydrate before updating so cold-start saves preserve other brands.
    await _hydrateIfNeeded(now: current);
    final existing = _cache[brandId];
    if (existing != null &&
        !existing.isExpired(current) &&
        existing.isShareLink &&
        sourceKind != 'SHARE_LINK') {
      return;
    }
    _cache[brandId] = AttributionRecord(
      brandId: brandId,
      token: trimmed,
      expiresAt: current.add(ttl),
      sourceKind: sourceKind,
    );
    await _persist();
  }

  Future<bool> hasShareAttributionForBrand(
    String brandId, {
    DateTime? now,
  }) async {
    await _hydrateIfNeeded(now: now);
    final current = (now ?? DateTime.now()).toUtc();
    final record = _cache[brandId];
    if (record == null) return false;
    if (record.isExpired(current)) {
      _cache.remove(brandId);
      await _persist();
      return false;
    }
    return record.isShareLink;
  }

  String? peekForBrand(String brandId, {DateTime? now}) {
    final record = _cache[brandId];
    if (record == null) return null;
    if (record.isExpired((now ?? DateTime.now()).toUtc())) {
      _cache.remove(brandId);
      return null;
    }
    return record.token;
  }

  Future<String?> readForBrand(String brandId, {DateTime? now}) async {
    await _hydrateIfNeeded(now: now);
    final current = (now ?? DateTime.now()).toUtc();
    final record = _cache[brandId];
    if (record == null) return null;
    if (record.isExpired(current)) {
      _cache.remove(brandId);
      await _persist();
      return null;
    }
    return record.token;
  }

  Future<void> clearForBrand(String brandId) async {
    await _hydrateIfNeeded();
    if (_cache.remove(brandId) != null) {
      await _persist();
    }
  }

  Future<void> clearAll() async {
    _cache.clear();
    _hydrated = true;
    try {
      await _storage.delete(attributionStorageKey);
    } catch (_) {
      // Best-effort clear.
    }
  }
}

final attributionTokenStoreProvider = Provider<AttributionTokenStore>(
  (ref) => AttributionTokenStore(),
);
