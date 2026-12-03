/// Pure logic that converts an extracted image palette into a Material 3
/// [ColorScheme].
///
/// This library has no widget dependencies so it can be unit-tested in
/// isolation. Material types come from `package:material_ui` (the same widget
/// source re-used by `package:material_3_expressive`), and the
/// `ColorScheme.harmonized()` extension is re-exported by
/// `package:material_3_expressive` via `package:dynamic_color`.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart' show Colors;
import 'package:material_ui/material_ui.dart'
    show Brightness, Color, ColorScheme, DynamicSchemeVariant;
import 'package:oklch_dart/oklch_dart.dart';

/// Bridge converting [OKLCHColor] values to material_ui [Color]s.
extension UIColorBridge on OKLCHColor {
  /// Converts this OKLCH colour into a [Color].
  Color toColor() {
    final rgb = toColorData();
    return Color.from(alpha: rgb.a, red: rgb.r, green: rgb.g, blue: rgb.b);
  }
}

/// Maximum chroma allowed for derived container tones.
///
/// Containers should stay subtle next to their saturated accent colors, so
/// the palette chroma is clamped when tinting container roles.
final double kMaxContainerChroma = 0.1;

/// Frequency-weighted average luminance below which a palette is treated as
/// dark.
///
/// sRGB relative luminance (the scale returned by [Color.computeLuminance])
/// is perceptually non-linear: mid-grey sits near 0.32, not 0.5, so a
/// threshold of 0.5 would classify many visually-light palettes as dark.
/// Photo palettes also skew towards darker shadows and backgrounds, which
/// biases the weighted average down; 0.4 sits between the perceptual midpoint
/// and the photographic bias, so light-dominant images resolve to
/// [Brightness.light] while moody/dark images resolve to [Brightness.dark].
final double kDarkLuminanceThreshold = 0.28;

/// Builds a [ColorScheme] from an extracted image [palette].
///
/// The [palette] maps each [OKLCHColor] to its frequency; iteration order is
/// not relied upon and entries are sorted by frequency (descending) before
/// use. The most frequent color seeds [ColorScheme.fromSeed] to guarantee a
/// valid base scheme, then the second and third most frequent colors override
/// the `secondary` and `tertiary` roles (plus their container roles, derived
/// as low-chroma OKLCH tints).
///
/// If the palette contains fewer than three colors, the missing overrides are
/// skipped and the seeded defaults are kept. An empty palette falls back to
/// [greyScheme]. After the overrides are applied the scheme is passed through
/// `ColorScheme.harmonized()` (re-exported by `package:material_3_expressive`)
/// to bring the overrides in tone with the primary palette.
///
/// The [brightness] defaults to `null`, which derives it from the palette:
/// each colour's [Color.computeLuminance] is weighted by its frequency and
/// averaged, then compared against [kDarkLuminanceThreshold] to choose
/// [Brightness.dark] or [Brightness.light]. Pass a non-null [brightness] to
/// override the derived value. If the total frequency weight is zero, the
/// fallback is [Brightness.light].
ColorScheme schemeFromPalette(
  Map<OKLCHColor, int> palette, {
  Brightness? brightness,
  DynamicSchemeVariant variant = DynamicSchemeVariant.content,
}) {
  final colors = palette.keys.toList();

  brightness = brightness ?? _brightnessFromPalette([colors.last]);

  if (palette.isEmpty) {
    return greyScheme(brightness: brightness);
  }

  final Color primaryColor = colors[0].toColor();
  final secondaryColor = colors[1];
  final tertiaryColor = colors[2];
  OKLCHColor surfaceColor = colors.last;

  print('Initial surface lightness: ${surfaceColor.lightness}');

  if (brightness == Brightness.dark) {
    // if surface color is bright
    if (surfaceColor.lightness > 0.5) {
      // darken it
      final newLightness = 0.5 - ((1 - surfaceColor.lightness) / 0.3 * 0.5);
      print('Surface color is too bright, darkening it: $newLightness');
      surfaceColor = OKLCHColor(
        newLightness,
        surfaceColor.chroma,
        surfaceColor.hue,
      );
    }
  } else {
    // if surface color is dark
    if (surfaceColor.lightness < 0.5) {
      // lighten it
      final newLightness = 1 - (surfaceColor.lightness / 2);
      print('Surface color is too dark, lightening it: $newLightness');
      surfaceColor = OKLCHColor(
        newLightness,
        surfaceColor.chroma,
        surfaceColor.hue,
      );
    }
  }

  final surfaceContainerColors = _containerColors(surfaceColor, brightness);

  ColorScheme scheme = ColorScheme.fromSeed(
    seedColor: primaryColor,
    brightness: brightness,
    dynamicSchemeVariant: variant,
    secondary: secondaryColor.toColor(),
    secondaryContainer: _containerColor(secondaryColor, brightness),
    onSecondaryContainer: _onContainerColor(secondaryColor, brightness),
    tertiary: tertiaryColor.toColor(),
    tertiaryContainer: _containerColor(tertiaryColor, brightness),
    onTertiaryContainer: _onContainerColor(tertiaryColor, brightness),
    surface: surfaceColor.toColor(),
    surfaceContainer: surfaceContainerColors[2],
    surfaceContainerLowest: surfaceContainerColors[0],
    surfaceContainerLow: surfaceContainerColors[1],
    surfaceContainerHigh: surfaceContainerColors[3],
    surfaceContainerHighest: surfaceContainerColors[4],
    onSurfaceVariant: _onContainerColor(surfaceColor, brightness),
  );

  return scheme; //.harmonized();
}

/// Returns a desaturated mid-grey neutral [ColorScheme].
///
/// Intended for the app's initial state before an image has been extracted.
/// A neutral grey seed makes [ColorScheme.fromSeed] generate an effectively
/// monochrome scheme.
ColorScheme greyScheme({Brightness brightness = Brightness.light}) {
  return ColorScheme.fromSeed(
    seedColor: const Color(0xFF9E9E9E),
    brightness: brightness,
  );
}

/// Derives a low-chroma container tint from [color] for [brightness].
Color _containerColor(OKLCHColor color, Brightness brightness) {
  final double chroma = math.min(color.chroma, kMaxContainerChroma);
  final double lightness = brightness == Brightness.light ? 0.92 : 0.29;
  return OKLCHColor(lightness, chroma, color.hue).toColor();
}

/// Returns a list of container tints (from lowest to highest elevation)
/// derived from [color] for [brightness].
///
/// The returned list has five entries ordered `[lowest, low, mid, high,
/// highest]`. The chroma is clamped to [kMaxContainerChroma] (containers stay
/// subtle) and only the lightness is stepped across the five tones, matching
/// Material 3 surface-container tonal ramps. The `mid` tone matches the value
/// used by [_containerColor] so the two helpers stay in sync.
List<Color> _containerColors(OKLCHColor color, Brightness brightness) {
  final double chroma = math.min(color.chroma, kMaxContainerChroma);
  final List<double> lightnesses = brightness == Brightness.light
      ? const [0.98, 0.94, 0.92, 0.90, 0.84]
      : const [0.11, 0.18, 0.29, 0.35, 0.42];
  return [
    for (final double lightness in lightnesses)
      OKLCHColor(lightness, chroma, color.hue).toColor(),
  ];
}

/// Derives a high-contrast on-container tone from [color] for [brightness].
Color _onContainerColor(OKLCHColor color, Brightness brightness) {
  final double chroma = math.min(color.chroma, kMaxContainerChroma) * 0.6;
  final double lightness = brightness == Brightness.light ? 0.26 : 0.90;
  return OKLCHColor(lightness, chroma, color.hue).toColor();
}

/// Derives a [Brightness] from [palette] by frequency-weighting each
/// colour's [Color.computeLuminance] and comparing the average against
/// [kDarkLuminanceThreshold].
///
/// Returns [Brightness.light] when the palette is empty or its total
/// frequency weight is zero (avoiding a divide-by-zero).
Brightness _brightnessFromPalette(List<OKLCHColor> palette) {
  int totalWeight = 0;
  double weightedLuminance = 0.0;
  for (final OKLCHColor color in palette) {
    totalWeight += 1;
    weightedLuminance += color.toColor().computeLuminance();
  }
  if (totalWeight == 0) {
    return Brightness.light;
  }
  final double average = weightedLuminance / totalWeight;
  return average < kDarkLuminanceThreshold ? Brightness.dark : Brightness.light;
}
