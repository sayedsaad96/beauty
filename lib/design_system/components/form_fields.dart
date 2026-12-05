import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class AppTextField extends StatelessWidget {
  const AppTextField({
    required this.label,
    this.controller,
    this.onChanged,
    this.helperText,
    this.errorText,
    this.enabled = true,
    this.maxLines = 1,
    this.keyboardType,
    this.inputFormatters,
    this.autofillHints,
    this.textDirection,
    this.prefix,
    super.key,
  });
  final String label;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final String? helperText;
  final String? errorText;
  final bool enabled;
  final int maxLines;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;
  final TextDirection? textDirection;
  final Widget? prefix;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: onChanged,
    enabled: enabled,
    maxLines: maxLines,
    keyboardType: keyboardType,
    inputFormatters: inputFormatters,
    autofillHints: autofillHints,
    textDirection: textDirection,
    decoration: _decoration(
      label,
      helperText,
      errorText,
    ).copyWith(prefixIcon: prefix),
  );
}

InputDecoration _decoration(
  String label,
  String? helperText,
  String? errorText,
) => InputDecoration(
  labelText: label,
  floatingLabelBehavior: FloatingLabelBehavior.always,
  helperText: helperText,
  errorText: errorText,
  helperMaxLines: 4,
  errorMaxLines: 4,
);

class AppTextArea extends AppTextField {
  const AppTextArea({
    required super.label,
    super.controller,
    super.onChanged,
    super.helperText,
    super.errorText,
    super.enabled,
    super.maxLines = 4,
    super.key,
  });
}

class AppSelect<T> extends StatelessWidget {
  const AppSelect({
    required this.label,
    required this.options,
    this.value,
    this.onChanged,
    this.helperText,
    this.errorText,
    super.key,
  });
  final String label;
  final Map<T, String> options;
  final T? value;
  final ValueChanged<T?>? onChanged;
  final String? helperText;
  final String? errorText;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<T>(
    key: ValueKey(value),
    initialValue: options.containsKey(value) ? value : null,
    isExpanded: true,
    decoration: _decoration(label, helperText, errorText),
    items: [
      for (final entry in options.entries)
        DropdownMenuItem<T>(
          value: entry.key,
          child: Text(
            entry.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ],
    onChanged: onChanged,
  );
}

class AppCheckbox extends StatelessWidget {
  const AppCheckbox({
    required this.label,
    required this.value,
    this.onChanged,
    this.helperText,
    this.errorText,
    super.key,
  });
  final String label;
  final bool value;
  final ValueChanged<bool?>? onChanged;
  final String? helperText;
  final String? errorText;

  @override
  Widget build(BuildContext context) => CheckboxListTile(
    title: Text(label),
    value: value,
    onChanged: onChanged,
    contentPadding: EdgeInsets.zero,
    controlAffinity: ListTileControlAffinity.leading,
    subtitle: _support(context, helperText, errorText),
  );
}

class AppSwitch extends StatelessWidget {
  const AppSwitch({
    required this.label,
    required this.value,
    this.onChanged,
    this.helperText,
    this.errorText,
    super.key,
  });
  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? helperText;
  final String? errorText;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    title: Text(label),
    value: value,
    onChanged: onChanged,
    contentPadding: EdgeInsets.zero,
    subtitle: _support(context, helperText, errorText),
  );
}

Widget? _support(BuildContext context, String? helper, String? error) {
  final text = error ?? helper;
  return text == null
      ? null
      : Text(
          text,
          style: error == null
              ? null
              : TextStyle(color: BeautyTokens.of(context).danger),
        );
}

class PhoneField extends StatelessWidget {
  const PhoneField({
    required this.label,
    this.controller,
    this.onChanged,
    this.helperText,
    this.errorText,
    this.enabled = true,
    super.key,
  });
  final String label;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final String? helperText;
  final String? errorText;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: AppTextField(
      label: label,
      controller: controller,
      onChanged: onChanged,
      helperText: helperText,
      errorText: errorText,
      enabled: enabled,
      keyboardType: TextInputType.phone,
      textDirection: TextDirection.ltr,
      autofillHints: const [AutofillHints.telephoneNumberNational],
      prefix: const Padding(
        padding: EdgeInsets.symmetric(horizontal: BeautySpacing.space8),
        child: Center(widthFactor: 1, child: Text('+20')),
      ),
    ),
  );
}

class OtpField extends StatelessWidget {
  const OtpField({
    required this.label,
    this.controller,
    this.onChanged,
    this.helperText,
    this.errorText,
    this.enabled = true,
    this.length = 6,
    super.key,
  }) : assert(length > 0);
  final String label;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final String? helperText;
  final String? errorText;
  final bool enabled;
  final int length;

  static final _otpFormatter = TextInputFormatter.withFunction(
    (_, value) => value.copyWith(
      text: String.fromCharCodes(
        value.text.codeUnits.map(
          (unit) => unit >= 0x660 && unit <= 0x669 ? unit - 0x630 : unit,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => AppTextField(
    label: label,
    controller: controller,
    onChanged: onChanged,
    helperText: helperText,
    errorText: errorText,
    enabled: enabled,
    keyboardType: TextInputType.number,
    textDirection: TextDirection.ltr,
    autofillHints: const [AutofillHints.oneTimeCode],
    inputFormatters: [
      _otpFormatter,
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(length),
    ],
  );
}
