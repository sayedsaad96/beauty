/// Normalizes an Egyptian mobile number to E.164 or throws [FormatException].
String normalizeEgyptianMobile(String input) {
  final normalized = String.fromCharCodes(
    input.trim().runes.map(
      (rune) => rune >= 0x660 && rune <= 0x669 ? rune - 0x660 + 0x30 : rune,
    ),
  );
  final local = RegExp(r'^01[0125][0-9]{8}$');
  final international = RegExp(r'^\+201[0125][0-9]{8}$');
  if (local.hasMatch(normalized)) return '+20${normalized.substring(1)}';
  if (international.hasMatch(normalized)) return normalized;
  throw const FormatException('Invalid Egyptian mobile number');
}
