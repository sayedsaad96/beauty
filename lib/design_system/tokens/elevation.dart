import 'package:beauty/design_system/tokens/colors.dart';
import 'package:flutter/painting.dart' show BoxShadow, Color, Offset;

/// Plum-tinted elevation of design-system.md §3.
abstract final class BeautyElevation {
  /// Tint of every shadow.
  static const color = BeautyColors.primary;

  /// Cards.
  static const e1 = <BoxShadow>[
    BoxShadow(offset: Offset(0, 2), blurRadius: 8, color: Color(0x142B2028)),
  ];

  /// Buttons and the navigation bar.
  static const e2 = <BoxShadow>[
    BoxShadow(offset: Offset(0, 8), blurRadius: 20, color: Color(0x382B2028)),
  ];

  /// Sheets, toasts and dialogs.
  static const e3 = <BoxShadow>[
    BoxShadow(offset: Offset(0, 12), blurRadius: 30, color: Color(0x402B2028)),
  ];
}
