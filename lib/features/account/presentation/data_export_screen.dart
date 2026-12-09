import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/account/data/account_repository.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class DataExportScreen extends ConsumerStatefulWidget {
  const DataExportScreen({this.onBack, super.key});

  final VoidCallback? onBack;

  @override
  ConsumerState<DataExportScreen> createState() => _DataExportScreenState();
}

class _DataExportScreenState extends ConsumerState<DataExportScreen> {
  final _uuid = const Uuid();
  late final String _intentId = _uuid.v4();

  bool _submitting = false;
  bool _submitted = false;
  bool _offline = false;
  String? _error;

  Future<void> _requestExport() async {
    if (_submitting || _submitted) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _submitting = true;
      _offline = false;
      _error = null;
    });

    final result = await ref
        .read(accountRepositoryProvider)
        .requestDataExport(intentId: _intentId);
    if (!mounted) return;

    if (!result.isSuccess) {
      final err = result.error!;
      setState(() {
        _submitting = false;
        _offline = err.code == 'TRANSPORT_FAILURE';
        _error =
            err.code == 'FORBIDDEN_SCOPE' ||
                err.code == 'FEATURE_DISABLED' ||
                err.code == 'NOT_FOUND'
            ? l10n.accountExportUnavailable
            : l10n.onboardingSaveFailed;
      });
      return;
    }

    setState(() {
      _submitting = false;
      _submitted = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppTopBar(
        title: l10n.accountExportTitle,
        backLabel: l10n.designBack,
        onBack: widget.onBack,
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(BeautySpacing.gutter),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_offline) ...[
                OfflineBanner(onReconnect: _requestExport),
                const SizedBox(height: BeautySpacing.space16),
              ] else if (_error != null) ...[
                Semantics(
                  liveRegion: true,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.dangerContainer,
                      borderRadius: BeautyRadii.md,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(BeautySpacing.space12),
                      child: Text(
                        _error!,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.danger,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: BeautySpacing.space16),
              ],
              AppCard(
                child: _submitted
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              ExcludeSemantics(
                                child: Icon(
                                  LucideIcons.circleCheck,
                                  color: colors.success,
                                ),
                              ),
                              const SizedBox(width: BeautySpacing.space10),
                              Expanded(
                                child: Text(
                                  l10n.accountExportSubmittedTitle,
                                  style: textTheme.titleMedium,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: BeautySpacing.space8),
                          Text(
                            l10n.accountExportSubmittedBody,
                            style: textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              l10n.accountExportHeading,
                              style: textTheme.titleLarge,
                            ),
                          ),
                          const SizedBox(height: BeautySpacing.space8),
                          Text(
                            l10n.accountExportDescription,
                            style: textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: BeautySpacing.space20),
                          AppButton(
                            label: l10n.accountExportRequestCta,
                            loading: _submitting,
                            icon: const Icon(LucideIcons.download),
                            onPressed: _submitting ? null : _requestExport,
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
