import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/model/profile/data/model_profile_repository.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class ModelOpenCallScreen extends ConsumerStatefulWidget {
  const ModelOpenCallScreen({this.onBack, super.key});

  final VoidCallback? onBack;

  @override
  ConsumerState<ModelOpenCallScreen> createState() =>
      _ModelOpenCallScreenState();
}

class _ModelOpenCallScreenState extends ConsumerState<ModelOpenCallScreen> {
  final _uuid = const Uuid();
  final _projectsCtrl = TextEditingController();
  final _availCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();

  AsyncViewStatus _status = AsyncViewStatus.loading;
  bool _isActive = false;
  String? _compType;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _projectsCtrl.dispose();
    _availCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final data = await ref
          .read(modelProfileRepositoryProvider)
          .fetchOpenCall();
      if (!mounted) return;
      _projectsCtrl.text = data.projectTypes.join(', ');
      _availCtrl.text = data.availabilityNote ?? '';
      _bioCtrl.text = data.bio ?? '';
      setState(() {
        _isActive = data.isActive;
        _compType = data.compensationType;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final res = await ref
        .read(modelProfileRepositoryProvider)
        .saveOpenCall(
          data: ModelOpenCallData(
            isActive: _isActive,
            projectTypes: _projectsCtrl.text
                .split(',')
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .toList(growable: false),
            availabilityNote: _availCtrl.text.trim().isEmpty
                ? null
                : _availCtrl.text.trim(),
            compensationType: _compType,
            bio: _bioCtrl.text.trim().isEmpty ? null : _bioCtrl.text.trim(),
          ),
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    setState(() => _saving = false);
    final l10n = AppLocalizations.of(context)!;
    if (res.isSuccess) {
      AppToast.show(
        context,
        l10n.modelOpenCallSavedToast,
        tone: AppToastTone.success,
      );
    } else {
      AppToast.show(context, res.error!.messageKey, tone: AppToastTone.danger);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppTopBar(title: l10n.modelOpenCallTitle, onBack: widget.onBack),
      body: SafeArea(
        top: false,
        child: AsyncStateView<bool>(
          status: _status,
          data: _isActive,
          onRetry: _load,
          dataBuilder: (context, _) => ListView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.modelOpenCallActiveSwitch),
                value: _isActive,
                onChanged: (v) => setState(() => _isActive = v),
              ),
              const SizedBox(height: BeautySpacing.space12),
              TextField(
                controller: _projectsCtrl,
                decoration: InputDecoration(
                  labelText: l10n.modelProfileWorkTypesLabel,
                ),
              ),
              const SizedBox(height: BeautySpacing.space12),
              Wrap(
                spacing: BeautySpacing.space8,
                children: [
                  for (final c in const [null, 'PAID', 'TFP', 'NEGOTIABLE'])
                    ChoiceChip(
                      label: Text(
                        c == 'PAID'
                            ? l10n.directoryCompPaid
                            : c == 'TFP'
                            ? l10n.directoryCompTfp
                            : c == 'NEGOTIABLE'
                            ? l10n.directoryCompNegotiable
                            : l10n.directoryCompAll,
                      ),
                      selected: _compType == c,
                      onSelected: (_) => setState(() => _compType = c),
                    ),
                ],
              ),
              const SizedBox(height: BeautySpacing.space12),
              TextField(
                controller: _availCtrl,
                decoration: InputDecoration(
                  labelText: l10n.modelOpenCallAvailabilityLabel,
                ),
              ),
              const SizedBox(height: BeautySpacing.space12),
              TextField(
                controller: _bioCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: l10n.modelProfileBioLabel,
                ),
              ),
              const SizedBox(height: BeautySpacing.space16),
              AppButton(
                label: l10n.designSave,
                loading: _saving,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
