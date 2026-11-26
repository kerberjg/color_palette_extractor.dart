// A whimsical Material 3 Expressive gallery that starts life in neutral
// greys. Pick a photo, its palette gets extracted with
// `color_palette_extractor`, and the whole app morphs from grey to
// full colour over three seconds.

import 'dart:io';

import 'package:color_palette_extractor/color_palette_extractor.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oklch_dart/oklch_dart.dart';

import 'palette_theme.dart';

ValueNotifier<DynamicSchemeVariant> _variantNotifier =
    ValueNotifier<DynamicSchemeVariant>(DynamicSchemeVariant.content);

ValueNotifier<Brightness?> _brightnessNotifier = ValueNotifier<Brightness?>(
  null,
);

void main() {
  runApp(const _PaletteMorphApp());
}

/// Root of the app: owns the theme animation and the extracted palette.
class _PaletteMorphApp extends StatefulWidget {
  const _PaletteMorphApp();

  @override
  State<_PaletteMorphApp> createState() => _PaletteMorphAppState();
}

class _PaletteMorphAppState extends State<_PaletteMorphApp>
    with SingleTickerProviderStateMixin {
  final ImagePicker _picker = ImagePicker();

  /// Non-color theme tokens; only its color scheme is swapped per frame.
  final M3EThemeData _baseData = M3EThemeData.light();

  late final AnimationController _controller;
  late final CurvedAnimation _curve;

  ColorScheme _startScheme = greyScheme();
  ColorScheme _targetScheme = greyScheme();

  File? _imageFile;
  Map<OKLCHColor, int> _palette = const <OKLCHColor, int>{};
  bool _picking = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _curve = CurvedAnimation(parent: _controller, curve: Curves.easeInOutCubic);
    _variantNotifier.addListener(() {
      final ColorScheme target = schemeFromPalette(
        _palette,
        variant: _variantNotifier.value,
        brightness: _brightnessNotifier.value,
      );
      setState(() {
        // Morph from wherever the colours are right now.
        _startScheme = _currentScheme;
        _targetScheme = target;
      });
    });

    _brightnessNotifier.addListener(() {
      final Brightness? brightness = _brightnessNotifier.value;
      final ColorScheme target = schemeFromPalette(
        _palette,
        brightness: brightness,
        variant: _variantNotifier.value,
      );
      setState(() {
        // Morph from wherever the colours are right now.
        _startScheme = _currentScheme;
        _targetScheme = target;
      });
    });
  }

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// The scheme currently on screen, given the animation's progress.
  ColorScheme get _currentScheme =>
      ColorScheme.lerp(_startScheme, _targetScheme, _curve.value);

  Future<void> _pickImage() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final XFile? picked = await _picker.pickImage(
        source: ImageSource.gallery,
      );
      if (picked == null) return;
      final img.Image? decoded = img.decodeImage(
        await File(picked.path).readAsBytes(),
      );
      if (decoded == null) {
        if (!mounted) return;
        M3ESnackbar.show(
          context,
          message: 'The computer squinted but could not read that image.',
        );
        return;
      }

      Map<OKLCHColor, int> palette = extractPaletteWithFrequencies(
        decoded,
        paletteSize: 6,
        exaggerateChroma: true,
        sortOrder: PaletteSortOrder.ui,
      );
      // palette = Map.fromEntries(
      //   palette.entries.toList()..sort(
      //     (MapEntry<OKLCHColor, int> a, MapEntry<OKLCHColor, int> b) =>
      //         a.value.compareTo(b.value),
      //   ),
      // );

      final ColorScheme target = schemeFromPalette(
        palette,
        variant: _variantNotifier.value,
      );
      setState(() {
        _imageFile = File(picked.path);
        _palette = palette;
        // Morph from wherever the colours are right now.
        _startScheme = _currentScheme;
        _targetScheme = target;
      });
      _controller.forward(from: 0);
      if (!mounted) return;
      M3ESnackbar.show(
        context,
        message: 'Fresh colours detected! Watch the app change its outfit.',
      );
    } on Exception catch (_) {
      if (!mounted) return;
      M3ESnackbar.show(
        context,
        message: 'That photo resisted being painted. Try another one!',
      );
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (BuildContext context, Widget? child) {
        return M3EMaterialApp(
          title: 'Palette Playground',
          themeAnimationDuration: Duration.zero,
          data: _baseData.withColorScheme(
            M3EColorScheme.fromColorScheme(_currentScheme),
          ),
          home: _GalleryPage(
            onPickImage: _pickImage,
            picking: _picking,
            imageFile: _imageFile,
            palette: _palette,
          ),
        );
      },
    );
  }
}

/// The page shown inside [M3EMaterialApp]: navigation, gallery and FAB.
class _GalleryPage extends StatefulWidget {
  const _GalleryPage({
    required this.onPickImage,
    required this.picking,
    required this.imageFile,
    required this.palette,
  });

  final VoidCallback onPickImage;
  final bool picking;
  final File? imageFile;
  final Map<OKLCHColor, int> palette;

  @override
  State<_GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<_GalleryPage> {
  int _navIndex = 0;
  String _title = _destinations[0].label!;

  double _sliderValue = 0.4;
  double _wavyValue = 0.65;
  bool _switchOn = true;
  final Set<String> _selectedChips = <String>{'Playful'};

  void _toggleChip(String label) {
    setState(() {
      if (!_selectedChips.remove(label)) {
        _selectedChips.add(label);
      }
    });
  }

  void _showDialog() {
    M3EDialog.show(
      context,
      dialog: M3EDialog(
        title: 'A palette secret',
        content: const Text(
          'Every colour you see was hiding inside your photo. '
          'The extractor just turned up the volume.',
        ),
        actions: <Widget>[
          M3EButton(
            label: Text('Delightful!'),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  void _showSnackbar() {
    M3ESnackbar.show(
      context,
      message: 'Bippity-boppity',
      actionLabel: 'Here comes the zoppity',
      onAction: () => debugPrint('Yessir'),
    );
  }

  static const List<M3ENavigationBarDestination> _destinations =
      <M3ENavigationBarDestination>[
        M3ENavigationBarDestination(icon: Icon(M3EIcons.toys), label: 'Toys'),
        M3ENavigationBarDestination(icon: Icon(M3EIcons.image), label: 'Muse'),
        M3ENavigationBarDestination(icon: Icon(M3EIcons.info), label: 'About'),
        M3ENavigationBarDestination(
          icon: Icon(M3EIcons.music_note),
          label: 'Music',
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final M3EColorScheme scheme = M3ETheme.of(context).colorScheme;
    return Scaffold(
      appBar: M3EAppBar.top(
        // Dropdown title
        titleText: _title,
        actions: <Widget>[
          M3EIconButton(
            variant: M3EIconButtonVariant.standard,
            icon: const Icon(M3EIcons.palette),
            tooltip: 'Paint the app with a photo',
            onPressed: widget.onPickImage,
          ),
          ListenableBuilder(
            listenable: _brightnessNotifier,
            builder: (BuildContext context, Widget? child) =>
                /// ternary lightmode switcher (none/light/dark)
                M3EIconButton(
                  icon: switch (_brightnessNotifier.value) {
                    null => const Icon(M3EIcons.brightness_auto),
                    Brightness.light => const Icon(M3EIcons.brightness_high),
                    Brightness.dark => const Icon(M3EIcons.brightness_low),
                  },
                  onPressed: () {
                    // Cycle through brightness modes: null -> light -> dark -> null
                    _brightnessNotifier.value =
                        switch (_brightnessNotifier.value) {
                          null => Brightness.light,
                          Brightness.light => Brightness.dark,
                          Brightness.dark => null,
                        };
                  },
                ),
          ),
        ],
      ),
      floatingActionButton: M3EExtendedFab(
        label: widget.picking ? 'Mixing paints...' : 'Paint the app',
        icon: const Icon(M3EIcons.image),
        onPressed: widget.picking ? null : widget.onPickImage,
      ),
      bottomNavigationBar: M3ENavigationBar(
        selectedIndex: _navIndex,
        onDestinationSelected: (int index) => setState(() {
          _navIndex = index;
          _title = _destinations[index].label!;
        }),
        destinations: _destinations,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              scheme.surface,
              scheme.tertiaryContainer.withValues(alpha: 0.35),
            ],
          ),
        ),
        child: switch (_navIndex) {
          1 => _MusePage(imageFile: widget.imageFile, palette: widget.palette),
          2 => const _AboutPage(),
          _ => _toysPage(),
        },
      ),
    );
  }

  /// The interactive widget playground.
  Widget _toysPage() {
    final M3EColorScheme scheme = M3ETheme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: <Widget>[
        const _SectionTitle('Buttons of every flavour'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            M3EButton(label: Text('Filled'), onPressed: _showSnackbar),
            M3EButton(
              label: Text('Tonally tidy'),
              style: M3EButtonStyle.tonal,
              onPressed: _showSnackbar,
            ),
            M3EButton(
              label: Text('Outlined'),
              style: M3EButtonStyle.outlined,
              onPressed: _showSnackbar,
            ),
            M3EButton(
              label: Text('Elevated'),
              style: M3EButtonStyle.elevated,
              size: M3EButtonSize.lg,
              icon: const Icon(M3EIcons.auto_awesome),
              onPressed: _showDialog,
            ),
            M3EButton(
              label: Text('Just text'),
              style: M3EButtonStyle.text,
              size: M3EButtonSize.sm,
              onPressed: _showSnackbar,
            ),
          ],
        ),
        const SizedBox(height: 24),
        const _SectionTitle('Slide into colour'),
        M3ESlider(
          value: _sliderValue,
          onChanged: (double value) => setState(() => _sliderValue = value),
        ),
        const SizedBox(height: 12),
        M3ESlider.wavy(
          value: _wavyValue,
          onChanged: (double value) => setState(() => _wavyValue = value),
        ),
        Text(
          'Waviness: ${(_wavyValue * 100).round()}% '
          'Silliness: ${(_sliderValue * 100).round()}%',
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 24),
        const _SectionTitle('Pick your vibe'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final String label in <String>[
              'Playful',
              'Dreamy',
              'Earthy',
              'Electric',
            ])
              M3EChip(
                label: label,
                type: M3EChipType.filter,
                selected: _selectedChips.contains(label),
                onPressed: () => _toggleChip(label),
              ),
            const M3EChip(label: 'Assist me', type: M3EChipType.assist),
            const M3EChip(
              label: 'Just here to suggest',
              type: M3EChipType.suggestion,
            ),
          ],
        ),
        const SizedBox(height: 24),
        const _SectionTitle('Flips and fills'),
        Row(
          children: <Widget>[
            const Text('Keep things expressive'),
            const Spacer(),
            M3ESwitch(
              value: _switchOn,
              onChanged: (bool value) => setState(() => _switchOn = value),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const M3ETextField(
          label: 'Name your new palette',
          supportingText: 'Sunset argument? Forest conspiracy? Go wild.',
        ),
        const SizedBox(height: 24),
        const _SectionTitle('Card sharpens up'),
        Column(
          children: <Widget>[
            M3ECard(
              variant: M3ECardVariant.elevated,
              onPressed: _showDialog,
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Elevated: I float above your expectations.'),
              ),
            ),
            const SizedBox(height: 12),
            M3ECard(
              variant: M3ECardVariant.filled,
              onPressed: _showDialog,
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Filled: stuffed full of extracted colour.'),
              ),
            ),
            const SizedBox(height: 12),
            M3ECard(
              variant: M3ECardVariant.outlined,
              onPressed: _showDialog,
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Outlined: thinking inside the lines, colourly.'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        const _SectionTitle('Make some noise'),
        Wrap(
          spacing: 8,
          children: <Widget>[
            M3EButton(
              label: Text('Show a dialog'),
              icon: const Icon(M3EIcons.chat),
              onPressed: _showDialog,
            ),
            M3EButton(
              label: Text('Send a snack'),
              style: M3EButtonStyle.tonal,
              icon: const Icon(M3EIcons.cookie),
              onPressed: _showSnackbar,
            ),
          ],
        ),
      ],
    );
  }
}

/// Small heading used between gallery sections.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final M3EColorScheme scheme = M3ETheme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: scheme.primary,
        ),
      ),
    );
  }
}

/// Shows the picked photo (or a nudge to pick one) and the palette swatches.
class _MusePage extends StatelessWidget {
  const _MusePage({required this.imageFile, required this.palette});

  final File? imageFile;
  final Map<OKLCHColor, int> palette;

  @override
  Widget build(BuildContext context) {
    final M3EColorScheme scheme = M3ETheme.of(context).colorScheme;
    final File? imageFile = this.imageFile;
    return ListView(
      padding: const EdgeInsets.fromLTRB(48, 0, 48, 96),
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.all(16),
          child: AspectRatio(
            aspectRatio: 1,
            child: imageFile == null
                ? M3ECard(
                    variant: M3ECardVariant.outlined,
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: <Widget>[
                          Icon(
                            M3EIcons.image,
                            size: 48,
                            color: scheme.secondary,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'No photo yet! Tap "Paint the app" and the whole '
                            'interface will change its outfit to match.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  )
                : ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Image.file(imageFile, fit: BoxFit.cover),
                  ),
          ),
        ),
        const SizedBox(height: 24),
        const _SectionTitle('Palette Preview'),
        M3ESlider.wavy(value: 0.5, onChanged: (_) {}, dotSize: 0),
        const SizedBox(height: 16),
        if (palette.isEmpty)
          Text(
            'Your palette is hiding. Pick a photo to reveal it.',
            style: TextStyle(color: scheme.onSurfaceVariant),
          )
        else
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              for (final MapEntry<OKLCHColor, int> entry in palette.entries)
                _Swatch(color: entry.key.toColor(), weight: entry.value),
            ],
          ),
        // Dynamic scheme variant selector
        Row(
          children: <Widget>[
            const Text('Variant:'),
            const SizedBox(width: 8),
            DropdownButton<DynamicSchemeVariant>(
              value: _variantNotifier.value,
              onChanged: (DynamicSchemeVariant? newValue) {
                if (newValue != null) {
                  _variantNotifier.value = newValue;
                }
              },
              items: DynamicSchemeVariant.values
                  .map<DropdownMenuItem<DynamicSchemeVariant>>((
                    DynamicSchemeVariant value,
                  ) {
                    return DropdownMenuItem<DynamicSchemeVariant>(
                      value: value,
                      child: Text(value.toString().split('.').last),
                    );
                  })
                  .toList(),
            ),
          ],
        ),
        // Primary, secondary, and tertiary color preview
        Row(
          children: <Widget>[
            _Swatch(color: scheme.primary, weight: 100),
            _Swatch(color: scheme.secondary, weight: 100),
            _Swatch(color: scheme.tertiary, weight: 100),
            _Swatch(color: scheme.emphasis, weight: 100),
          ],
        ),
      ],
    );
  }
}

/// A single circular swatch sized by how often the colour appears.
class _Swatch extends StatelessWidget {
  const _Swatch({required this.color, required this.weight});

  final Color color;
  final int weight;

  @override
  Widget build(BuildContext context) {
    const double minDiameter = 36;
    const double maxDiameter = 72;
    final double diameter =
        minDiameter + (weight / 100).clamp(0, 1) * (maxDiameter - minDiameter);
    return Tooltip(
      message: 'Frequency: $weight',
      waitDuration: const Duration(milliseconds: 300),
      child: Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: color, width: 2),
        ),
      ),
    );
  }
}

/// A short explanation of what this app does.
class _AboutPage extends StatelessWidget {
  const _AboutPage();

  @override
  Widget build(BuildContext context) {
    final M3EColorScheme scheme = M3ETheme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: <Widget>[
        const _SectionTitle('What is this place?'),
        M3ECard(
          variant: M3ECardVariant.filled,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'This app is born grey and dreams in colour. Pick a '
                  'photo and color_palette_extractor digs out its most '
                  'frequent colours, builds a Material 3 colour scheme '
                  'from them, and every widget on screen morphs over '
                  'three luxurious seconds.',
                ),
                const SizedBox(height: 12),
                Text(
                  'Built with package:material_3_expressive widgets, '
                  'which happily reshare their colour roles as the '
                  'scheme animates.',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        const _SectionTitle('Try this'),
        const Text(
          '1. Tap "Paint the app".\n'
          '2. Choose a photo with strong colours.\n'
          '3. Watch the grey world bloom.\n'
          '4. Pick another photo mid-morph for a colour smoothie.',
        ),
      ],
    );
  }
}
