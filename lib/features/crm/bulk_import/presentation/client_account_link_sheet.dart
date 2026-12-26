import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/crm/data/crm_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

/// Client-initiated consent-based account linking sheet (FR-C02, AT-34).
/// Never links automatically; requires phone OTP verification + explicit consent.
class ClientAccountLinkSheet extends ConsumerStatefulWidget {
  const ClientAccountLinkSheet({
    required this.brandName,
    this.onConfirmLink,
    this.linkRequestId,
    this.onConfirmServerLink,
    super.key,
  });

  final String brandName;
  final void Function(String otpCode)? onConfirmLink;
  final String? linkRequestId;
  final Future<Result<String, CommandError>> Function(
    String linkRequestId,
    bool consentGranted,
  )?
  onConfirmServerLink;

  @override
  ConsumerState<ClientAccountLinkSheet> createState() =>
      _ClientAccountLinkSheetState();
}

class _ClientAccountLinkSheetState
    extends ConsumerState<ClientAccountLinkSheet> {
  static const _uuid = Uuid();
  final _otpCtrl = TextEditingController();
  bool _consent = false;
  bool _submitting = false;
  String? _statusMessage;
  bool _isError = false;

  @override
  void dispose() {
    _otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final otp = _otpCtrl.text.trim();
    if (!_consent || !RegExp(r'^\d{6}$').hasMatch(otp) || _submitting) return;

    if (widget.onConfirmLink != null) {
      widget.onConfirmLink!(otp);
      return;
    }

    final reqId = widget.linkRequestId?.trim() ?? '';
    if (reqId.isEmpty) return;

    setState(() {
      _submitting = true;
      _statusMessage = null;
      _isError = false;
    });
    final res = widget.onConfirmServerLink != null
        ? await widget.onConfirmServerLink!(reqId, _consent)
        : await ref
              .read(crmRepositoryProvider)
              .confirmAccountLink(
                linkRequestId: reqId,
                consentGranted: _consent,
                intentId: _uuid.v4(),
              );
    if (!mounted) return;
    if (res.isSuccess) {
      setState(() {
        _submitting = false;
        _isError = false;
        _statusMessage = 'تم تأكيد ربط الحساب بنجاح.';
      });
    } else {
      setState(() {
        _submitting = false;
        _isError = true;
        _statusMessage =
            'تعذّر ربط الحساب (${res.error?.code ?? 'ERROR'}). تأكدي من صحة رمز OTP والموافقة.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final validOtp = RegExp(r'^\d{6}$').hasMatch(_otpCtrl.text.trim());
    final canSubmit = _consent && validOtp && !_submitting;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(BeautySpacing.gutter),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTopBar(title: 'ربط سجل العميلة — ${widget.brandName}'),
            const SizedBox(height: BeautySpacing.space8),
            Text(
              'لا يتم ربط الحساب تلقائيًا أبدًا. يُشترط تأكيد ملكية رقم الهاتف عبر رمز OTP وموافقتكِ الصريحة.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: BeautySpacing.space12),
            TextField(
              controller: _otpCtrl,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(
                labelText: 'رمز التحقق (6 أرقام)',
              ),
              onChanged: (_) => setState(() {}),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _consent,
              title: const Text('أوافق على ربط حجوزاتي السابقة بهذا البراند.'),
              onChanged: (v) => setState(() => _consent = v ?? false),
            ),
            if (_statusMessage != null) ...[
              const SizedBox(height: BeautySpacing.space8),
              Text(
                _statusMessage!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: _isError ? Theme.of(context).colorScheme.error : null,
                ),
              ),
            ],
            const SizedBox(height: BeautySpacing.space12),
            AppButton(
              label: _submitting ? 'جارٍ التأكيد...' : 'تأكيد الربط',
              onPressed: canSubmit ? _confirm : null,
            ),
          ],
        ),
      ),
    );
  }
}
