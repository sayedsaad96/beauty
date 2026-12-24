import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Occasion tags approved for curated editorial collections (FR-D11, CL-03).
enum CollectionOccasion { soiree, engagement, bridal }

String collectionOccasionLabelAr(CollectionOccasion occasion) =>
    switch (occasion) {
      CollectionOccasion.soiree => 'سوارية',
      CollectionOccasion.engagement => 'خطوبة',
      CollectionOccasion.bridal => 'عرائس',
    };

class EditorialCollectionItem {
  const EditorialCollectionItem({
    required this.id,
    required this.title,
    required this.occasion,
    required this.brandName,
    required this.isLicensed,
    required this.isPublished,
    this.isClientUgc = false,
  });

  final String id;
  final String title;
  final CollectionOccasion occasion;
  final String brandName;
  final bool isLicensed;
  final bool isPublished;
  final bool isClientUgc;

  /// Only licensed, published platform-curated items may appear (no client UGC).
  bool get isEligibleForDisplay => isLicensed && isPublished && !isClientUgc;
}

class EditorialCollection {
  const EditorialCollection({
    required this.id,
    required this.title,
    required this.occasion,
    required this.items,
  });

  final String id;
  final String title;
  final CollectionOccasion occasion;
  final List<EditorialCollectionItem> items;

  List<EditorialCollectionItem> get visibleItems =>
      items.where((item) => item.isEligibleForDisplay).toList(growable: false);
}

/// Defaults to empty until backed by a flag-enabled CMS endpoint.
final editorialCollectionsProvider = Provider<List<EditorialCollection>>(
  (ref) => const [],
);
