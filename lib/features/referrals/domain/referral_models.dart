import 'package:flutter_riverpod/flutter_riverpod.dart';

class ReferralProgramState {
  const ReferralProgramState({
    required this.referralCode,
    required this.usedCount,
    required this.maxRewards,
    required this.termsAccepted,
  });

  final String referralCode;
  final int usedCount;
  final int maxRewards;
  final bool termsAccepted;

  bool get isLimitReached => usedCount >= maxRewards;
  bool get canShare =>
      termsAccepted && !isLimitReached && referralCode.isNotEmpty;

  ReferralProgramState copyWith({bool? termsAccepted}) => ReferralProgramState(
    referralCode: referralCode,
    usedCount: usedCount,
    maxRewards: maxRewards,
    termsAccepted: termsAccepted ?? this.termsAccepted,
  );
}

final referralProgramProvider = Provider<ReferralProgramState>(
  (ref) => const ReferralProgramState(
    referralCode: '',
    usedCount: 0,
    maxRewards: 5,
    termsAccepted: false,
  ),
);
