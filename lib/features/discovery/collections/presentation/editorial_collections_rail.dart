import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/discovery/collections/data/editorial_collections_repository.dart';
import 'package:beauty/features/discovery/collections/domain/editorial_collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Flag-gated Editorial Collections rail (`editorial_collections_rail`, default OFF).
/// Renders nothing when the flag is disabled or no licensed published items exist.
class EditorialCollectionsRail extends ConsumerWidget {
  const EditorialCollectionsRail({this.onOpenItem, super.key});

  final ValueChanged<EditorialCollectionItem>? onOpenItem;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref
        .watch(featureFlagsProvider)
        .value
        .isEnabled('editorial_collections_rail');
    if (!enabled) return const SizedBox.shrink();

    final directCollections = ref.watch(editorialCollectionsProvider);
    final rawCollections = directCollections.isNotEmpty
        ? directCollections
        : (ref.watch(editorialCollectionsAsyncProvider).value ?? const []);
    final collections = rawCollections
        .where((c) => c.visibleItems.isNotEmpty)
        .toList(growable: false);
    if (collections.isEmpty) return const SizedBox.shrink();

    final textTheme = Theme.of(context).textTheme;
    final colors = BeautyTokens.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('مجموعات مختارة للمناسبات', style: textTheme.titleLarge),
        const SizedBox(height: BeautySpacing.space8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final collection in collections)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    end: BeautySpacing.space12,
                  ),
                  child: SizedBox(
                    width: 210,
                    child: AppCard(
                      onPressed: () => EditorialCollectionSheet.show(
                        context,
                        collection: collection,
                        onOpenItem: onOpenItem,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: colors.primaryContainer,
                              borderRadius: BeautyRadii.sm,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: BeautySpacing.space8,
                                vertical: BeautySpacing.space4,
                              ),
                              child: Text(
                                collectionOccasionLabelAr(collection.occasion),
                                style: textTheme.labelSmall,
                              ),
                            ),
                          ),
                          const SizedBox(height: BeautySpacing.space8),
                          Text(collection.title, style: textTheme.titleSmall),
                          const SizedBox(height: BeautySpacing.space4),
                          Text(
                            '${collection.visibleItems.length} إطلالة مرخّصة',
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: BeautySpacing.space16),
      ],
    );
  }
}

class EditorialCollectionSheet extends StatelessWidget {
  const EditorialCollectionSheet({
    required this.collection,
    this.onOpenItem,
    super.key,
  });

  final EditorialCollection collection;
  final ValueChanged<EditorialCollectionItem>? onOpenItem;

  static Future<void> show(
    BuildContext context, {
    required EditorialCollection collection,
    ValueChanged<EditorialCollectionItem>? onOpenItem,
  }) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => EditorialCollectionSheet(
      collection: collection,
      onOpenItem: onOpenItem,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final visible = collection.visibleItems;
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(BeautySpacing.gutter),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTopBar(
              title:
                  '${collection.title} — ${collectionOccasionLabelAr(collection.occasion)}',
            ),
            const SizedBox(height: BeautySpacing.space8),
            Text(
              'محتوى تحريري مرخّص فقط دون مشاركات عميلات غير مرخّصة.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: BeautySpacing.space12),
            for (final item in visible) ...[
              AppCard(
                onPressed: onOpenItem == null
                    ? null
                    : () {
                        Navigator.of(context).pop();
                        onOpenItem!(item);
                      },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.title, style: textTheme.titleSmall),
                    Text(
                      '${item.brandName} · ${collectionOccasionLabelAr(item.occasion)}',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: BeautySpacing.space8),
            ],
          ],
        ),
      ),
    );
  }
}
