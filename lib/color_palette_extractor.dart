library;

import 'dart:math';

import 'package:image/image.dart' as img;
import 'package:oklch_dart/oklch_dart.dart';

/// Axis size for the 3D bucket grid of colors.
/// This determines how finely the color space is divided into discrete buckets.
/// It MUST be an odd number to ensure a center for each axis.
const int kColorBucketsAxisSize = 7;

/// The factor by which to exaggerate the chroma of palette colors when [exaggerateChroma] is true.
const double kChromaExaggerationFactor = 1.33;

/// The order in which to sort the extracted palette colors.
enum PaletteSortOrder {
  /// Sort by frequency of occurrence (descending).
  frequency,

  /// Sort by visual similarity.
  // similarity,

  /// Sort by chroma.
  chroma,

  /// Sort by lightness.
  lightness,

  /// Sort by hue.
  hue,

  // Special order
  special,

  // Default
  bleh,

  // Prominence
  prominence,

  // Album: first color is the most frequent, followed by highest chromas
  album,

  // UI: Similar to album, but last color is the least chromatic one (used for BG)
  ui,
}

/// Given an [img.Image] file, extracts the palette of themost dominant colors.
///
/// Returns a [List] of length [paletteSize] containing the most dominant colors extracted from the image.
List<OKLCHColor> extractPalette(
  /// The image file to extract the palette from.
  img.Image file, {

  /// The number of colors to extract for the palette.
  int paletteSize = 6,

  /// Whether to exaggerate the palette colors.
  bool exaggerateChroma = false,

  /// Whether to sort the resulting palette by frequency.
  /// If false, will sort by visual similarity.
  PaletteSortOrder sortOrder = PaletteSortOrder.frequency,
}) {
  final Map<OKLCHColor, int> frequencies = extractPaletteWithFrequencies(
    file,
    paletteSize: paletteSize,
    exaggerateChroma: exaggerateChroma,
    sortOrder: sortOrder,
  );

  return frequencies.keys.toList();
}

/// Given an [img.Image] file, extracts the palette of themost dominant colors.
///
/// Returns a [Map] where the keys are the palette colors and the values are their frequencies.
Map<OKLCHColor, int> extractPaletteWithFrequencies(
  /// The image file to extract the palette from.
  img.Image file, {

  /// The number of colors to extract for the palette.
  int paletteSize = 6,

  /// Whether to exaggerate the palette colors.
  bool exaggerateChroma = false,

  /// The order in which to sort the extracted palette colors.
  PaletteSortOrder sortOrder = PaletteSortOrder.frequency,
}) {
  final int maxAxisIndex = kColorBucketsAxisSize - 1;

  // Discrete 3D array of color buckets.
  // Each axis corresponds to one of the 3 color components.
  List<List<OKLCHColor>> lchBuckets = List.generate(
    kColorBucketsAxisSize * kColorBucketsAxisSize * kColorBucketsAxisSize, //
    (_) => List.empty(growable: true),
    growable: false,
  );

  // Number of pre-palette samples
  final int sampleCount = paletteSize - 2;

  // Handle animated images
  for (img.Image frame in file.frames) {
    // Get image pixels and distribute in discrete buckets
    for (img.Pixel px in frame) {
      // discard sub-alpha pixels
      if (px.a < 255) continue;

      OKLCHColor lch = OKLCHColor.fromColorData(
        ColorData(px.r / 255, px.g / 255, px.b / 255, 1),
      );

      int x = (lch.l * maxAxisIndex).round();
      int y = (lch.c * maxAxisIndex).round();
      int z = (lch.h * maxAxisIndex).round();

      lchBuckets.at3D(x, y, z).add(lch);
    }
  }

  // Sort by occupancy (descending)
  lchBuckets.sort((a, b) => b.length.compareTo(a.length));

  // Sample mean color for all non-empty buckets
  // Map<int, int> modeCounts = {}; // max size: lchBuckets.length
  List<_OKLCHColorX> bucketMeans = [];
  for (List<OKLCHColor> bucket in lchBuckets) {
    if (bucket.isNotEmpty) {
      OKLCHColor mode = _groupedMeanColor(bucket);
      bucketMeans.add(mode.withFrequency(bucket.length));
      // modeCounts[mode.hashCode] = max(
      //   modeCounts[mode.hashCode] ?? 0,
      //   bucket.length,
      // );
    }
  }

  _OKLCHColorX averageColor = _groupedMeanColor(bucketMeans);

  // Sample top 2x candidates from all buckets
  // This is done to ensure we have varied-enough candidates for diversity selection.
  // Sampling just `sampleCount` failed manual testing.
  List<_OKLCHColorX> candidates = bucketMeans.take(sampleCount * 2).toList();

  // Merge candidates similar enough
  final double kMergeThreshold =
      0.10; // Example threshold for merging similar colors
  final double kHueThreshold = 25.0; // Example threshold for hue difference
  {
    final List<_OKLCHColorX> toScan = List.from(candidates);
    final Map<_OKLCHColorX, List<_OKLCHColorX>> mergedCandidates = {};

    // loop while
    while ( // dart format off
      toScan.isNotEmpty &&
      !((toScan.length + mergedCandidates.keys.length) <= paletteSize)
    ) {
      // dart format on
      final candidate = toScan.removeAt(0);

      List<_OKLCHColorX> similar = [];
      for (final other in toScan) {
        if ( //
        candidate.distanceTo(other) < kMergeThreshold &&
            (candidate.hueDifference(other) < kHueThreshold) //
            ) {
          similar.add(other);
        }

        if (toScan.length + mergedCandidates.keys.length <= paletteSize) {
          break;
        }
      }

      toScan.removeWhere((other) => similar.contains(other));

      mergedCandidates[candidate] = similar;
    }

    // Do merge (weighted by frequency)
    final List<_OKLCHColorX> merged = [];
    for (final entry in mergedCandidates.entries) {
      final candidate = entry.key;
      final similar = entry.value;
      final all = [candidate, ...similar];
      merged.add(_groupedMeanColor(all));
    }

    // add back leftover toScan
    candidates = [...merged, ...toScan];
  }

  List<_OKLCHColorX> palette = switch (sortOrder) {
    /*
     *  Bleh
     */
    PaletteSortOrder.bleh => [...candidates],
    /*
     *  Sort by frequency (descending)
     */
    PaletteSortOrder.frequency =>
      candidates..sort((a, b) => b.frequency.compareTo(a.frequency)),
    //  PaletteSortOrder.similarity:
    //   // Implement similarity-based sorting if needed
    //   break;
    /*
     *  Sort by chroma (descending)
     */
    PaletteSortOrder.chroma => candidates..sort((a, b) => b.c.compareTo(a.c)),
    /*
     *  Sort by lightness (descending)
     */
    PaletteSortOrder.lightness =>
      candidates..sort((a, b) => b.l.compareTo(a.l)),
    /*
     *  Sort by hue (descending)
     */
    PaletteSortOrder.hue => candidates..sort((a, b) => b.h.compareTo(a.h)),
    /*
     *  Special sorting method
     */
    PaletteSortOrder.special => () {
      final firstCandidate = candidates.first;
      // Sort candidates by distance from the global average color (maximize diversity)
      candidates.sort((a, b) {
        double distA = a.distanceTo(averageColor);
        double distB = b.distanceTo(averageColor);
        return distB.compareTo(distA); // descending order
      });

      final palette =
          <_OKLCHColorX>{
            ...candidates.take(sampleCount),
            firstCandidate,
            candidates[sampleCount],
            candidates.last,
          }.toList();

      // _OKLCHColorX newMode = _groupedMeanColor(palette);
      // // Sort by distance from each other (doubles close)
      // palette.sort((a, b) {
      //   return modeCounts[b.hashCode]!.compareTo(modeCounts[a.hashCode]!);
      // });

      // Sort by frequency (descending)
      palette.sort((a, b) => b.frequency.compareTo(a.frequency));

      // Stacked sort: the intent is to sort the colors by visual similarity.
      // This sort order was determined by experimentation.

      // sort by chroma
      palette.sort((a, b) => b.chroma.compareTo(a.chroma));
      // sort by lightness
      palette.sort((a, b) => b.lightness.compareTo(a.lightness));
      // sort by hue
      palette.sort((a, b) => b.hue.compareTo(a.hue));

      return palette;
    }(),
    /*
     *  Sort by prominence (descending)
     */
    PaletteSortOrder.prominence => () {
      // lightness, chroma, hue, frequency, prominence, contrast
      List<(double, double, double, double, double, double)> tmp = [];
      // gather basic data
      double totalFreq = 0;
      for (var color in candidates) {
        totalFreq += color.frequency;
        tmp.add((
          color.lightness,
          color.chroma,
          color.hue,
          color.frequency.toDouble(),
          0,
          0,
        ));
      }

      // percentage frequency
      for (int i = 0; i < tmp.length; i++) {
        var (l, c, h, freq, prom, cont) = tmp[i];
        tmp[i] = (l, c, h, freq, freq / totalFreq, cont);
      }

      // prominence
      for (int i = 0; i < tmp.length; i++) {
        var (l, c, h, freq, prom, cont) = tmp[i];
        /*
         *  PROMINENCE FORMULA
         */
        // final double prominence = sqrt(l) * sqrt((2 * c) * freq);
        final double prominence = pow(l * l + ((2 * c)), freq) as double;
        tmp[i] = (l, c, h, freq, prominence, cont);
      }

      // sort by prominence (descending)
      tmp.sort(
        (a, b) => b.$5.compareTo(a.$5),
      ); // $5 refers to the fifth element in the tuple (prominence)

      // take top n
      final paletteTmp = tmp.take(paletteSize).toList();

      // calculate contrast
      // contrast: reciprocal of sum of distances to all other colors in the palette
      for (int i = 0; i < paletteTmp.length; i++) {
        final a = OKLCHColor(
          paletteTmp[i].$1,
          paletteTmp[i].$2,
          paletteTmp[i].$3,
        );
        double distances = 0;
        for (int j = 0; j < paletteTmp.length; j++) {
          if (i == j) continue;
          final b = OKLCHColor(
            paletteTmp[j].$1,
            paletteTmp[j].$2,
            paletteTmp[j].$3,
          );
          final distance = a.distanceTo(b);
          distances += distance.abs();
        }
        final double contrast = distances == 0 ? 0 : 1 / distances;

        var (l, c, h, freq, prom, cont) = paletteTmp[i];
        paletteTmp[i] = (l, c, h, freq, prom, contrast);
        print('Contrast for color (${a.rgbHex}): $contrast');
      }

      // sort by contrast + prominence + frequency + chroma (descending)
      paletteTmp.sort(
        (a, b) => (b.$6 + b.$5 + b.$4 / 4 + b.$2 * 4).compareTo(
          a.$6 + a.$5 + a.$4 / 4 + a.$2 * 4,
        ),
      ); // $6 refers to the sixth element in the tuple (contrast)

      final palette =
          paletteTmp.map((t) {
            var (l, c, h, freq, prom, cont) = t;
            return _OKLCHColorX(l, c, h, (freq * 1000).toInt());
          }).toList();

      return palette;
    }(),
    /*
     *  [PaletteSortOrder.album]
     */
    PaletteSortOrder.album => () {
      // Sort by frequency (descending)
      final frequencySorted = [...candidates]
        ..sort((a, b) => b.frequency.compareTo(a.frequency));

      // Take most frequent
      final first = frequencySorted.first;
      frequencySorted.remove(first);

      // Sort by chroma
      final chromaSorted = [...frequencySorted]
        ..sort((a, b) => b.chroma.compareTo(a.chroma));

      return [first, ...chromaSorted.take(paletteSize - 1)];
    }(),
    /*
     *  [PaletteSortOrder.ui]
     */
    PaletteSortOrder.ui => () {
      // Sort by frequency (descending)
      final frequencySorted = [...candidates]
        ..sort((a, b) => b.frequency.compareTo(a.frequency));

      // Take most frequent
      final first = frequencySorted.first;
      frequencySorted.remove(first);

      // Take least chromatic from top-n frequent.
      final leastChroma =
          (frequencySorted.take(paletteSize - 1).toList()
                ..sort((a, b) => a.backgroundness.compareTo(b.backgroundness)))
              .toList()
              .take(1)
              .toList()[0];

      // Remove least chroma from the frequencySorted list
      frequencySorted.remove(leastChroma);

      // Sort by chroma
      final chromaSorted = [...frequencySorted]
        ..sort((a, b) => b.chroma.compareTo(a.chroma));

      return [...chromaSorted.take(paletteSize - 2), leastChroma, first];
    }(),
  };

  if (palette.length > paletteSize) {
    palette = palette.take(paletteSize).toList();
  }

  // Exaggerate the chromas
  for (int i = 0; i < palette.length; i++) {
    palette[i] = _OKLCHColorX(
      palette[i].lightness,
      palette[i].chroma * (exaggerateChroma ? kChromaExaggerationFactor : 1),
      palette[i].hue,
      palette[i].frequency,
    );
  }

  return Map.fromEntries(
    palette.map((color) => MapEntry(color, color.frequency)),
  );
}

/// Calculates the mean color of a given bucket, weighted by frequency.
_OKLCHColorX _groupedMeanColor(List<OKLCHColor> bucket) {
  double accL = 0;
  double accC = 0;
  double accH = 0;
  double count = 0;

  int frequency = 0;

  for (int i = 0; i < bucket.length; i++) {
    int weight =
        bucket[i]
                is _OKLCHColorX //
            ? (bucket[i] as _OKLCHColorX).frequency
            : 1;

    frequency += weight;

    accL += bucket[i].lightness * weight;
    accC += bucket[i].chroma * weight;
    accH += bucket[i].hue * weight;
    count += weight;
  }

  return _OKLCHColorX(
    accL / count,
    accC / count,
    accH / count, //
    frequency,
  );
}

/// Extension on [List] to provide 3D indexing.
/// Assumes the list represents a cube with equal dimensions along each axis.
extension _List3D<T> on List<T> {
  /// Access element at 3D index (x, y, z).
  T at3D(int x, int y, int z) {
    // print('accessing 3D index: ($x, $y, $z)');
    // axis size (assuming cube)
    int axis = pow(length, 1 / 3).round();
    // print('axis size: $axis');

    int index = //
        z + axis * (y + axis * x);

    return this[index];
  }
}

/// Extended [OKLCHColor] with frequency information.
/// To be used with [_groupedMeanColor].
class _OKLCHColorX extends OKLCHColor {
  /// Frequency of occurrence of the color in its given set.
  final int frequency;

  _OKLCHColorX(super.lightness, super.chroma, super.hue, this.frequency)
    : super();
}

/// Extension on [OKLCHColor] to provide axis-normalized values and frequency handling.
extension _OKLCHColorExtension on OKLCHColor {
  /// Axis-normalized lightness.
  double get l => lightness;

  /// Axis-normalized chroma.
  double get h => hue / 360.0;

  /// Axis-normalized hue.
  double get c => chroma * 2.0;

  _OKLCHColorX withFrequency(int frequency) {
    return _OKLCHColorX(lightness, chroma, hue, frequency);
  }

  double distanceTo(OKLCHColor other) {
    final labA = OKLABColor.fromOKLCH(this);
    final labB = OKLABColor.fromOKLCH(other);
    return sqrt(
      // dart format off
      pow(labA.lightness - labB.lightness, 2) +
      pow(labA.a - labB.a, 2) +
      pow(labA.b - labB.b, 2)
      // dart format on
    );
  }

  double get backgroundness {
    // A simple heuristic for backgroundness: low chroma and high lightness
    return (1.0 - c) * l;
  }

  double hueDifference(OKLCHColor other) {
    double diff = (hue - other.hue).abs();
    return diff > 180.0 ? 360.0 - diff : diff;
  }
}
