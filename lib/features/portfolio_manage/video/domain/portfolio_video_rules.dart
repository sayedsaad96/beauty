/// Client-side advisory limits mirroring planned server rules for P1-02
/// short portfolio videos (`PORTFOLIO_VIDEO`, default OFF · FR-B09, FR-B14, NFR-10).
class PortfolioVideoSpec {
  const PortfolioVideoSpec({
    this.maxDurationSeconds = 30,
    this.maxSizeBytes = 25 * 1024 * 1024,
    this.requirePosterFrame = true,
    this.autoplayOnCellular = false,
  });

  final int maxDurationSeconds;
  final int maxSizeBytes;
  final bool requirePosterFrame;
  final bool autoplayOnCellular;
}

class PortfolioVideoValidation {
  const PortfolioVideoValidation({required this.allowed, this.errorMessage});

  final bool allowed;
  final String? errorMessage;
}

PortfolioVideoValidation validatePortfolioVideo({
  required bool flagEnabled,
  required int durationSeconds,
  required int sizeBytes,
  required bool hasPosterFrame,
  PortfolioVideoSpec spec = const PortfolioVideoSpec(),
}) {
  if (!flagEnabled) {
    return const PortfolioVideoValidation(
      allowed: false,
      errorMessage: 'رفع الفيديو غير مفعّل حاليًا (بانتظار قرار FR-B14).',
    );
  }
  if (durationSeconds <= 0 || durationSeconds > spec.maxDurationSeconds) {
    return PortfolioVideoValidation(
      allowed: false,
      errorMessage:
          'مدة الفيديو يجب أن تكون بين 1 و ${spec.maxDurationSeconds} ثانية.',
    );
  }
  if (sizeBytes <= 0 || sizeBytes > spec.maxSizeBytes) {
    final maxMb = spec.maxSizeBytes ~/ (1024 * 1024);
    return PortfolioVideoValidation(
      allowed: false,
      errorMessage: 'حجم الفيديو يتجاوز الحد الأقصى ($maxMb ميجابايت).',
    );
  }
  if (spec.requirePosterFrame && !hasPosterFrame) {
    return const PortfolioVideoValidation(
      allowed: false,
      errorMessage: 'يجب إرفاق صورة غلاف (Poster) للفيديو.',
    );
  }
  return const PortfolioVideoValidation(allowed: true);
}
