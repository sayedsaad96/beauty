import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/discovery/collections/domain/editorial_collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class EditorialCollectionsRepository {
  Future<List<EditorialCollection>> fetchCollections();
}

CollectionOccasion inferCollectionOccasion({
  required String title,
  String? subtitle,
  String? placement,
}) {
  final haystack = '$title ${subtitle ?? ''} ${placement ?? ''}'.toLowerCase();
  if (haystack.contains('عرائس') ||
      haystack.contains('عروس') ||
      haystack.contains('bridal')) {
    return CollectionOccasion.bridal;
  }
  if (haystack.contains('خطوبة') || haystack.contains('engagement')) {
    return CollectionOccasion.engagement;
  }
  return CollectionOccasion.soiree;
}

List<EditorialCollection> mapEditorialCollectionRows(
  List<Map<String, dynamic>> rows,
) {
  final grouped = <String, _CollectionAccumulator>{};
  for (final row in rows) {
    final collectionId = row['collection_id'] as String?;
    final itemId = row['item_id'] as String?;
    if (collectionId == null || itemId == null) continue;
    final title = row['title'] as String? ?? '';
    final subtitle = row['subtitle'] as String?;
    final placement = row['placement'] as String?;
    final displayRank = (row['display_rank'] as num?)?.toInt() ?? 0;
    final occasion = inferCollectionOccasion(
      title: title,
      subtitle: subtitle,
      placement: placement,
    );
    final acc = grouped.putIfAbsent(
      collectionId,
      () => _CollectionAccumulator(
        id: collectionId,
        title: title,
        occasion: occasion,
        displayRank: displayRank,
      ),
    );
    final licenseId = row['portfolio_license_id'];
    final itemType = row['item_type'] as String? ?? '';
    acc.items.add(
      EditorialCollectionItem(
        id: itemId,
        title: subtitle != null && subtitle.trim().isNotEmpty
            ? subtitle
            : title,
        occasion: occasion,
        brandName: itemType.isEmpty ? title : itemType,
        isLicensed: licenseId != null,
        isPublished: true,
        isClientUgc: false,
      ),
    );
  }

  final sorted = grouped.values.toList()
    ..sort((a, b) => a.displayRank.compareTo(b.displayRank));
  return sorted
      .map(
        (acc) => EditorialCollection(
          id: acc.id,
          title: acc.title,
          occasion: acc.occasion,
          items: acc.items,
        ),
      )
      .toList(growable: false);
}

final class _CollectionAccumulator {
  _CollectionAccumulator({
    required this.id,
    required this.title,
    required this.occasion,
    required this.displayRank,
  });

  final String id;
  final String title;
  final CollectionOccasion occasion;
  final int displayRank;
  final List<EditorialCollectionItem> items = [];
}

class SupabaseEditorialCollectionsRepository
    implements EditorialCollectionsRepository {
  const SupabaseEditorialCollectionsRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<EditorialCollection>> fetchCollections() async {
    final rows = await _client
        .from('v_p1_editorial_collections')
        .select(
          'collection_id,title,subtitle,placement,display_rank,item_id,item_type,portfolio_license_id',
        )
        .order('display_rank', ascending: true);
    return mapEditorialCollectionRows(
      rows.map((r) => Map<String, dynamic>.from(r)).toList(growable: false),
    );
  }
}

final editorialCollectionsRepositoryProvider =
    Provider<EditorialCollectionsRepository?>((ref) {
      try {
        return SupabaseEditorialCollectionsRepository(
          ref.watch(supabaseClientProvider),
        );
      } catch (_) {
        return null;
      }
    });

final editorialCollectionsAsyncProvider =
    FutureProvider<List<EditorialCollection>>((ref) async {
      final enabled = ref
          .watch(featureFlagsProvider)
          .value
          .isEnabled('editorial_collections_rail');
      if (!enabled) return const [];
      final provided = ref.watch(editorialCollectionsProvider);
      if (provided.isNotEmpty) return provided;
      final repo = ref.watch(editorialCollectionsRepositoryProvider);
      if (repo == null) return const [];
      return repo.fetchCollections();
    });
