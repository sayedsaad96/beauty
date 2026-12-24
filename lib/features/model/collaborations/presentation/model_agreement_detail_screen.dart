import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/features/collab_shared/agreement/presentation/agreement_detail_view.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class ModelAgreementDetailScreen extends StatelessWidget {
  const ModelAgreementDetailScreen({
    required this.agreementId,
    this.onStartVerification,
    this.onReportSafety,
    this.onBack,
    super.key,
  });

  final String agreementId;
  final VoidCallback? onStartVerification;
  final VoidCallback? onReportSafety;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppTopBar(title: l10n.agreementDetailTitle, onBack: onBack),
      body: SafeArea(
        top: false,
        child: AgreementDetailView(
          agreementId: agreementId,
          isBrandView: false,
          isolationBannerText: l10n.modelCollabsIsolationBanner,
          onStartVerification: onStartVerification,
          onReportSafety: onReportSafety,
        ),
      ),
    );
  }
}
