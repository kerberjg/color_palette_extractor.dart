import 'dart:io';

import 'package:color_palette_extractor/color_palette_extractor.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'package:oklch_dart/oklch_dart.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      title: 'Color Palette',
      home: const PaletteScreen(),
    );
  }
}

class PaletteScreen extends StatefulWidget {
  const PaletteScreen({super.key});

  @override
  State<PaletteScreen> createState() => _PaletteScreenState();
}

ValueNotifier<Map<OKLCHColor, int>> palette =
    ValueNotifier<Map<OKLCHColor, int>>({});

ValueNotifier<int> paletteSize = ValueNotifier<int>(6);
ValueNotifier<bool> exaggerateChroma = ValueNotifier<bool>(true);
ValueNotifier<img.Image?> pickedImage = ValueNotifier<img.Image?>(null);
ValueNotifier<PaletteSortOrder> sortOrder =
    ValueNotifier<PaletteSortOrder>(PaletteSortOrder.frequency);

ValueNotifier<bool> mergeColors = ValueNotifier<bool>(true);
ValueNotifier<double> mergeThreshold = ValueNotifier<double>(0.10);
ValueNotifier<double> hueMergeThreshold = ValueNotifier<double>(25.0);

Future<void> doPalette() async {
  if (pickedImage.value == null) return;

  DateTime start = DateTime.now();
  final Map<OKLCHColor, int> extracted = extractPalette(
    pickedImage.value!,
    exaggerateChroma: exaggerateChroma.value,
    paletteSize: paletteSize.value,
    sortOrder: sortOrder.value,
    mergeColors: mergeColors.value,
    mergeThreshold: mergeThreshold.value,
    hueMergeThreshold: hueMergeThreshold.value,
  );
  palette.value = extracted;
  DateTime end = DateTime.now();
  print('Palette extraction took: ${end.difference(start).inMilliseconds} ms');
}

class _PaletteScreenState extends State<PaletteScreen> {
  final ImagePicker _picker = ImagePicker();

  File? _image;
  bool _picking = false;

  Future<void> _pickImage() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final XFile? picked =
          await _picker.pickImage(source: ImageSource.gallery);
      if (picked != null) {
        setState(() => _image = File(picked.path));
        pickedImage.value =
            img.decodeImage(await File(picked.path).readAsBytes());
        await doPalette();
      }
    } on Exception catch (error) {
      if (!mounted) return;
      await showCupertinoDialog<void>(
        context: context,
        builder: (BuildContext context) => CupertinoAlertDialog(
          title: const Text('Could not open the image'),
          content: Text('$error'),
          actions: <CupertinoDialogAction>[
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final File? image = _image;
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(
        middle: Text('Color Palette'),
      ),
      child: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              flex: 3,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Container(
                    width: 400,
                    padding: const EdgeInsets.all(16),
                    child: ListView(
                      padding: const EdgeInsets.all(8),
                      children: <Widget>[
                        Text(
                          'Controls',
                          style: CupertinoTheme.of(context)
                              .textTheme
                              .navTitleTextStyle,
                        ),
                        CupertinoListSection.insetGrouped(
                          header: Text('Palette Color Count',
                              style: CupertinoTheme.of(context)
                                  .textTheme
                                  .textStyle
                                  .copyWith(fontSize: 14)),
                          children: <Widget>[
                            // Palette color count slider
                            ListenableBuilder(
                              listenable: paletteSize,
                              builder: (context, _) => CupertinoListTile(
                                trailing: Text(
                                  paletteSize.value.toString(),
                                ),
                                title: CupertinoSlider(
                                    value: paletteSize.value.toDouble(),
                                    min: 1,
                                    max: 10,
                                    divisions: 9,
                                    onChanged: (double value) {
                                      paletteSize.value = value.toInt();
                                    },
                                    onChangeEnd: (double value) async {
                                      print('Palette size changed to $value');
                                      await doPalette();
                                      print('wassup?');
                                    }),
                              ),
                            ),
                            // Exaggerate Chroma toggle
                            CupertinoListTile(
                              title: Text('Exaggerate Chroma'),
                              trailing: ListenableBuilder(
                                listenable: exaggerateChroma,
                                builder: (context, _) => Row(
                                  children: <Widget>[
                                    CupertinoSwitch(
                                      value: exaggerateChroma.value,
                                      onChanged: (bool value) async {
                                        exaggerateChroma.value = value;
                                        await doPalette();
                                        print('wassup?');
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),

                        CupertinoListSection.insetGrouped(
                          header: Text('Merging'),
                          children: <Widget>[
                            // Merge Colors toggle
                            ListenableBuilder(
                              listenable: mergeColors,
                              builder: (context, _) => CupertinoListTile(
                                title: Text('Merge Colors'),
                                trailing: CupertinoSwitch(
                                  value: mergeColors.value,
                                  onChanged: (bool value) async {
                                    mergeColors.value = value;
                                    await doPalette();
                                  },
                                ),
                              ),
                            ),
                            // Merge Threshold slider
                            ListenableBuilder(
                              listenable: mergeThreshold,
                              builder: (context, _) => CupertinoListTile(
                                leading: Text('Merge Threshold'),
                                title: CupertinoSlider(
                                  value: mergeThreshold.value,
                                  divisions: 100,
                                  min: 0.0,
                                  max: 1.0,
                                  onChanged: (double value) {
                                    mergeThreshold.value = value;
                                  },
                                  onChangeEnd: (double value) async {
                                    await doPalette();
                                  },
                                ),
                                trailing: Text(
                                    mergeThreshold.value.toStringAsFixed(2)),
                              ),
                            ),
                            // Hue Merge Threshold slider
                            ListenableBuilder(
                              listenable: hueMergeThreshold,
                              builder: (context, _) => CupertinoListTile(
                                leading: Text('Hue Merge Threshold'),
                                title: CupertinoSlider(
                                  value: hueMergeThreshold.value,
                                  min: 0.0,
                                  max: 360.0,
                                  divisions: 360 ~/ 5,
                                  onChanged: (double value) async {
                                    hueMergeThreshold.value = value;
                                  },
                                  onChangeEnd: (double value) async {
                                    await doPalette();
                                  },
                                ),
                                trailing: Text(
                                    hueMergeThreshold.value.toStringAsFixed(0)),
                              ),
                            ),
                          ],
                        ),

                        // Sort order selector
                        ListenableBuilder(
                            listenable: sortOrder,
                            builder: (context, _) =>
                                RadioGroup<PaletteSortOrder>(
                                    groupValue: sortOrder.value,
                                    onChanged: (PaletteSortOrder? value) async {
                                      sortOrder.value =
                                          value ?? PaletteSortOrder.frequency;
                                      await doPalette();
                                    },
                                    child: CupertinoListSection.insetGrouped(
                                      header: Text(
                                        'Sort Order',
                                        style: CupertinoTheme.of(context)
                                            .textTheme
                                            .textStyle
                                            .copyWith(fontSize: 14),
                                      ),
                                      children: PaletteSortOrder.values
                                          .map((e) => CupertinoListTile(
                                                title: Text(e
                                                    .toString()
                                                    .split('.')
                                                    .last),
                                                leading: CupertinoRadio<
                                                    PaletteSortOrder>(
                                                  value: e,
                                                ),
                                              ))
                                          .toList(),
                                    ))),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: GestureDetector(
                        onTap: _pickImage,
                        child: image == null
                            ? _ImagePickerButton(
                                onPressed: _pickImage,
                                busy: _picking,
                              )
                            : ImagePreview(file: image),
                      ),
                    ),
                  ),
                  Container(width: 400),
                ],
              ),
            ),
            Divider(
              height: 1,
              color: CupertinoColors.systemGrey4.resolveFrom(context),
            ),
            ListenableBuilder(
                listenable: palette,
                builder: (context, _) {
                  final int totalFrequency = palette.value.values.fold<int>(
                    0,
                    (sum, frequency) => sum + frequency,
                  );

                  return Expanded(
                    flex: 2,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: <Widget>[
                          for (final MapEntry<OKLCHColor, int> entry
                              in palette.value.entries) ...<Widget>[
                            Expanded(
                                child: ColorSwatch(
                                    color: entry.key,
                                    totalFrequency: totalFrequency)),
                            if (entry != palette.value.entries.last)
                              const SizedBox(width: 12),
                          ],
                        ],
                      ),
                    ),
                  );
                }),
          ],
        ),
      ),
    );
  }
}

/// The tappable placeholder shown in the image area while nothing is selected.
class _ImagePickerButton extends StatelessWidget {
  const _ImagePickerButton({
    required this.onPressed,
    required this.busy,
  });

  final VoidCallback onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
          border: Border.all(
              color: CupertinoColors.systemGrey4.resolveFrom(context)),
          borderRadius: BorderRadius.circular(12),
          color: CupertinoColors.systemGrey6.resolveFrom(context)),
      child: SizedBox.expand(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            if (busy)
              const CupertinoActivityIndicator()
            else
              Icon(
                CupertinoIcons.photo,
                size: 42,
                color: CupertinoColors.systemGrey.resolveFrom(context),
              ),
            const SizedBox(height: 12),
            Text(
              busy ? 'Opening…' : 'Choose an image',
              style: TextStyle(
                fontSize: 17,
                color: CupertinoColors.label.resolveFrom(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows the selected image, scaled to fit the available space.
class ImagePreview extends StatelessWidget {
  const ImagePreview({super.key, required this.file});

  final File file;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.file(
        file,
        fit: BoxFit.contain,
        errorBuilder: (
          BuildContext context,
          Object error,
          StackTrace? stackTrace,
        ) =>
            Center(
          child: Text(
            'Could not display this image.',
            style: CupertinoTheme.of(context).textTheme.textStyle,
          ),
        ),
      ),
    );
  }
}

/// A square filled with [color], labelled with its selectabke hex code.
class ColorSwatch extends StatelessWidget {
  const ColorSwatch(
      {super.key, required this.color, required this.totalFrequency});

  final OKLCHColor color;
  final int totalFrequency;

  @override
  Widget build(BuildContext context) {
    final Color rgb = color.toColorData().toColor();
    // Light text on dark swatches, dark text on light ones.
    final bool onLight = rgb.computeLuminance() > 0.6;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: rgb,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        child: SelectableText(
          '${hexCode(rgb)}\n'
          '${color.toString()}\n'
          '${(palette.value[color]! / totalFrequency * 100).toStringAsFixed(0)}%',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            color: onLight ? CupertinoColors.label : CupertinoColors.white,
          ),
        ),
      ),
    );
  }
}

extension on ColorData {
  Color toColor() {
    return Color.from(
      alpha: a,
      red: r,
      green: g,
      blue: b,
    );
  }
}

/// Returns [color] as an upper-case `#RRGGBB` string.
String hexCode(Color color) {
  String channel(double value) =>
      (value * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
  final String hex = channel(color.r) + channel(color.g) + channel(color.b);
  return '#${hex.toUpperCase()}';
}
