import 'package:material_ui/material_ui.dart';

/// Motion tokens of design-system.md §4.
class BeautyMotion extends ThemeExtension<BeautyMotion> {
  const BeautyMotion({this.reducedMotion = false});

  /// True when transitions collapse to their end state and signature loops
  /// show static frames.
  final bool reducedMotion;

  static const motionFast = Duration(milliseconds: 200);
  static const motionBase = Duration(milliseconds: 350);
  static const motionScreen = Duration(milliseconds: 380);
  static const motionSheet = Duration(milliseconds: 420);
  static const motionEnter = Duration(milliseconds: 700);

  static const stagger1 = Duration(milliseconds: 80);
  static const stagger2 = Duration(milliseconds: 160);
  static const stagger3 = Duration(milliseconds: 260);
  static const stagger4 = Duration(milliseconds: 380);

  static const kenBurnsLoop = Duration(seconds: 18);
  static const foilSweepLoop = Duration(seconds: 7);
  static const sparkleLoop = Duration(milliseconds: 3200);
  static const shimmerLoop = Duration(milliseconds: 1600);

  static const easeStandard = Cubic(0.2, 0.7, 0.2, 1);
  static const easeEmphasized = Cubic(0.2, 0.8, 0.2, 1);

  /// The theme's motion, reduced when animations are disabled system-wide.
  static BeautyMotion of(BuildContext context) {
    final motion = Theme.of(context).extension<BeautyMotion>();
    if (motion == null) {
      throw StateError('BeautyMotion is missing. Use AppTheme.light().');
    }
    return MediaQuery.disableAnimationsOf(context) ? motion.reduced() : motion;
  }

  Duration get fast => reducedMotion ? Duration.zero : motionFast;
  Duration get base => reducedMotion ? Duration.zero : motionBase;
  Duration get screen => reducedMotion ? Duration.zero : motionScreen;
  Duration get sheet => reducedMotion ? Duration.zero : motionSheet;
  Duration get enter => reducedMotion ? Duration.zero : motionEnter;

  /// Delay of the n-th staggered item, counting from one.
  Duration stagger(int index) {
    if (reducedMotion) {
      return Duration.zero;
    }
    return switch (index) {
      1 => stagger1,
      2 => stagger2,
      3 => stagger3,
      _ => stagger4,
    };
  }

  /// False when Ken-Burns, foil sweep, sparkle and shimmer stay static.
  bool get loopsEnabled => !reducedMotion;

  BeautyMotion reduced() =>
      reducedMotion ? this : BeautyMotion(reducedMotion: true);

  @override
  BeautyMotion copyWith({bool? reducedMotion}) {
    return BeautyMotion(reducedMotion: reducedMotion ?? this.reducedMotion);
  }

  @override
  BeautyMotion lerp(covariant BeautyMotion? other, double t) {
    return t < 0.5 ? this : (other ?? this);
  }
}
