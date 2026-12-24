import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Client-initiated consent-based account linking sheet (FR-C02, AT-34).
/// Never links automatically; requires phone OTP verification + explicit consent.
class ClientAccountLinkSheet extends StatefulWidget {
  const ClientAccountLinkSheet({
    required this.brandName,
    required this.onConfirmLink,
    super.key,
  });

  final String brandName;
  final void Function(String otpCode) onConfirmLink;

  @override
  State<ClientAccountLinkSheet> createState() => _ClientAccountLinkSheetState();
}

class _ClientAccountLinkSheetState extends State<ClientAccountLinkSheet> {
  final _otpCtrl = TextEditingController();
  bool _consent = false;

  @override
  void dispose() {
    _otpCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final validOtp = RegExp(r'^\d{6}$').hasMatch(_otpCtrl.text.trim());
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
            const SizedBox(height: BeautySpacing.space12),
            AppButton(
              label: 'تأكيد الربط',
              onPressed: (_consent && validOtp)
                  ? () => widget.onConfirmLink(_otpCtrl.text.trim())
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
