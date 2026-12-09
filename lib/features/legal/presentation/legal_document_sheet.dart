import 'package:beauty/core/time/date_formatters.dart';
import 'package:beauty/design_system/components/overlays.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/legal/data/legal_documents_repository.dart';
import 'package:beauty/features/legal/domain/legal_document.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

String legalDocTitle(AppLocalizations l10n, LegalDocType docType) =>
    switch (docType) {
      LegalDocType.terms => l10n.legalDocType_TERMS,
      LegalDocType.privacy => l10n.legalDocType_PRIVACY,
      LegalDocType.contentPolicy => l10n.legalDocType_CONTENT_POLICY,
      LegalDocType.collaborationTerms => l10n.legalDocType_COLLABORATION_TERMS,
      LegalDocType.homeVisitSafety => l10n.legalDocType_HOME_VISIT_SAFETY,
      LegalDocType.rightsDeclaration => l10n.legalDocType_RIGHTS_DECLARATION,
    };

class LegalDocumentSheet extends ConsumerStatefulWidget {
  const LegalDocumentSheet({
    required this.docType,
    this.initialDocument,
    super.key,
  });

  final LegalDocType docType;
  final LegalDocument? initialDocument;

  static Future<void> show(
    BuildContext context, {
    required LegalDocType docType,
    LegalDocument? initialDocument,
  }) {
    final l10n = AppLocalizations.of(context)!;
    return AppBottomSheet.show<void>(
      context,
      title: legalDocTitle(l10n, docType),
      child: LegalDocumentSheet(
        docType: docType,
        initialDocument: initialDocument,
      ),
    );
  }

  @override
  ConsumerState<LegalDocumentSheet> createState() => _LegalDocumentSheetState();
}

class _LegalDocumentSheetState extends ConsumerState<LegalDocumentSheet> {
  AsyncViewStatus _status = AsyncViewStatus.loading;
  LegalDocument? _document;

  @override
  void initState() {
    super.initState();
    if (widget.initialDocument != null) {
      _document = widget.initialDocument;
      _status = AsyncViewStatus.data;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final doc = await ref
          .read(legalDocumentsRepositoryProvider)
          .fetchLatestDocument(widget.docType);
      if (!mounted) return;
      setState(() {
        _document = doc;
        _status = doc == null ? AsyncViewStatus.empty : AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    return AsyncStateView<LegalDocument>(
      status: _status,
      data: _document,
      message: _status == AsyncViewStatus.empty
          ? l10n.legalDocumentEmpty
          : l10n.onboardingLegalDocsUnavailable,
      onRetry: _load,
      dataBuilder: (context, doc) {
        final versionText = NumberFormat.decimalPattern('ar_EG')
            .format(doc.version);
        final publishedText = formatBranchDateTime(
          doc.publishedAt,
          pattern: 'y/M/d',
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surfaceAccent,
                borderRadius: BeautyRadii.md,
              ),
              child: Padding(
                padding: const EdgeInsets.all(BeautySpacing.space12),
                child: Wrap(
                  spacing: BeautySpacing.space16,
                  runSpacing: BeautySpacing.space4,
                  children: [
                    Text(
                      l10n.legalDocumentVersion(versionText),
                      style: textTheme.labelMedium?.copyWith(
                        color: colors.bronzeText,
                      ),
                    ),
                    Text(
                      l10n.legalDocumentPublishedAt(publishedText),
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: BeautySpacing.space16),
            SelectableText(doc.bodyMd, style: textTheme.bodyMedium),
          ],
        );
      },
    );
  }
}
