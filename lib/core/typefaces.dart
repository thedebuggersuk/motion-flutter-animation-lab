import 'package:flutter/widgets.dart';

/// Typeface roles used across MOTION.
///
/// MOTION deliberately relies on platform-installed typefaces rather than
/// bundling font files: every family below ships with iOS, and each role has
/// an Android fallback chain. This keeps the repository free of third-party
/// font licences while still giving every experience a distinct voice.
enum Typeface {
  /// Editorial serif (Georgia on iOS).
  serif('Georgia', ['Noto Serif', 'serif']),

  /// High-contrast display serif (Didot on iOS).
  display('Didot', ['Bodoni 72', 'Georgia', 'serif']),

  /// Old-style book serif (Baskerville on iOS).
  book('Baskerville', ['Georgia', 'Noto Serif', 'serif']),

  /// Monospace for receipts, codes and tabular figures.
  mono('Menlo', ['monospace']),

  /// Handwriting for Polaroid captions.
  hand('Snell Roundhand', ['Bradley Hand', 'Savoye LET', 'cursive']),

  /// Condensed grotesque for posters and tickets.
  condensed('Avenir Next Condensed', ['sans-serif-condensed', 'Roboto Condensed']),

  /// Geometric sans for product UI.
  sans('Avenir Next', ['Helvetica Neue', 'Roboto', 'sans-serif']);

  const Typeface(this.family, this.fallback);

  final String family;
  final List<String> fallback;

  TextStyle style({
    double size = 14,
    FontWeight weight = FontWeight.w400,
    Color? color,
    double? letterSpacing,
    double? height,
    FontStyle? fontStyle,
    List<FontFeature>? features,
  }) {
    return TextStyle(
      fontFamily: family,
      fontFamilyFallback: fallback,
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
      fontStyle: fontStyle,
      fontFeatures: features,
    );
  }
}

/// Small caps-style label used throughout the gallery and experiences.
TextStyle eyebrow(Color color, {double size = 10.5, double spacing = 2.2}) =>
    Typeface.sans.style(size: size, weight: FontWeight.w600, color: color, letterSpacing: spacing);
