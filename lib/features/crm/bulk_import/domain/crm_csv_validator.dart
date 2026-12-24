import 'package:beauty/core/format/phone.dart';

class CrmCsvRow {
  const CrmCsvRow({required this.displayName, required this.phoneE164});

  final String displayName;
  final String phoneE164;
}

class CrmCsvError {
  const CrmCsvError({required this.line, required this.reason});

  final int line;
  final String reason;
}

class CrmCsvValidationResult {
  const CrmCsvValidationResult({required this.validRows, required this.errors});

  final List<CrmCsvRow> validRows;
  final List<CrmCsvError> errors;
}

/// Validates `display_name,phone` CSV lines for P1 CRM bulk import (FR-C06).
CrmCsvValidationResult validateCrmCsv(String csvContent) {
  final valid = <CrmCsvRow>[];
  final errors = <CrmCsvError>[];
  final seenPhones = <String>{};

  final lines = csvContent.split(RegExp(r'\r?\n'));
  for (var i = 0; i < lines.length; i++) {
    final raw = lines[i].trim();
    if (raw.isEmpty) continue;
    // Skip optional header row.
    if (i == 0 && raw.toLowerCase().contains('phone')) continue;

    final parts = raw.split(',');
    if (parts.length < 2) {
      errors.add(CrmCsvError(line: i + 1, reason: 'صيغة غير مكتملة'));
      continue;
    }

    final name = parts[0].trim();
    final phoneRaw = parts[1].trim();
    if (name.length < 2 || name.length > 60) {
      errors.add(
        CrmCsvError(line: i + 1, reason: 'الاسم يجب أن يكون 2–60 حرفًا'),
      );
      continue;
    }

    String normalized;
    try {
      normalized = normalizeEgyptianMobile(phoneRaw);
    } on FormatException {
      errors.add(CrmCsvError(line: i + 1, reason: 'رقم هاتف مصري غير صالح'));
      continue;
    }

    if (!seenPhones.add(normalized)) {
      errors.add(CrmCsvError(line: i + 1, reason: 'رقم مكرر داخل الملف'));
      continue;
    }

    valid.add(CrmCsvRow(displayName: name, phoneE164: normalized));
  }

  return CrmCsvValidationResult(validRows: valid, errors: errors);
}
