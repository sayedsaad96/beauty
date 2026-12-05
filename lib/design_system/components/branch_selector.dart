import 'package:beauty/design_system/components/form_fields.dart';

class BranchSelector<T> extends AppSelect<T> {
  const BranchSelector({
    required super.label,
    required super.options,
    super.value,
    super.onChanged,
    super.helperText,
    super.errorText,
    super.key,
  });
}
